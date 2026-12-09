"""Async HTTP client with per-host rate limiting, concurrency cap, and retries."""

from __future__ import annotations

import asyncio
import time
from typing import Any
from urllib.parse import urlparse

import httpx


class AsyncRateLimitedClient:
    """Async httpx wrapper with per-host rate limiting, semaphore, and backoff retries."""

    def __init__(
        self,
        timeout: float = 15.0,
        max_concurrency: int = 8,
        min_interval_per_host: float = 0.25,
        max_retries: int = 3,
        backoff_base: float = 0.5,
        transport: httpx.AsyncBaseTransport | None = None,
    ) -> None:
        if max_concurrency < 1:
            raise ValueError("max_concurrency must be >= 1")
        if max_retries < 0:
            raise ValueError("max_retries must be >= 0")
        if min_interval_per_host < 0:
            raise ValueError("min_interval_per_host must be >= 0")

        self.timeout = timeout
        self.max_concurrency = max_concurrency
        self.min_interval_per_host = min_interval_per_host
        self.max_retries = max_retries
        self.backoff_base = backoff_base
        self._transport = transport

        self._semaphore = asyncio.Semaphore(max_concurrency)
        self._host_locks: dict[str, asyncio.Lock] = {}
        self._last_request_at: dict[str, float] = {}
        self._client: httpx.AsyncClient | None = None

    def _ensure_client(self) -> httpx.AsyncClient:
        if self._client is None or self._client.is_closed:
            kwargs: dict[str, Any] = {
                "timeout": httpx.Timeout(self.timeout),
                "follow_redirects": True,
                "headers": {
                    "User-Agent": "PakTool/0.1 (+https://github.com/paktool)",
                },
            }
            if self._transport is not None:
                kwargs["transport"] = self._transport
            self._client = httpx.AsyncClient(**kwargs)
        return self._client

    async def __aenter__(self) -> AsyncRateLimitedClient:
        self._ensure_client()
        return self

    async def __aexit__(self, exc_type: Any, exc_val: Any, exc_tb: Any) -> None:
        await self.aclose()

    async def aclose(self) -> None:
        """Close the underlying httpx.AsyncClient."""
        if self._client is not None and not self._client.is_closed:
            await self._client.aclose()
        self._client = None

    async def _wait_for_host_slot(self, url: str) -> None:
        if self.min_interval_per_host <= 0:
            return
        host = urlparse(url).netloc.lower() or "default"
        lock = self._host_locks.get(host)
        if lock is None:
            lock = asyncio.Lock()
            self._host_locks[host] = lock

        async with lock:
            now = time.monotonic()
            last = self._last_request_at.get(host)
            if last is not None:
                remaining = self.min_interval_per_host - (now - last)
                if remaining > 0:
                    await asyncio.sleep(remaining)
            self._last_request_at[host] = time.monotonic()

    def _retry_delay(self, attempt: int, response: httpx.Response | None = None) -> float:
        if response is not None and response.status_code == 429:
            retry_after = response.headers.get("Retry-After")
            if retry_after is not None:
                try:
                    parsed = float(retry_after.strip())
                    if parsed >= 0:
                        return min(parsed, 10.0)
                except ValueError:
                    pass
        return self.backoff_base * (2**attempt)

    async def _request(
        self,
        method: str,
        url: str,
        timeout: float | None = None,
        **kwargs: Any,
    ) -> httpx.Response:
        client = self._ensure_client()
        effective_timeout = self.timeout if timeout is None else timeout
        last_exc: Exception | None = None
        last_response: httpx.Response | None = None

        for attempt in range(self.max_retries + 1):
            await self._wait_for_host_slot(url)
            try:
                async with self._semaphore:
                    response = await client.request(
                        method,
                        url,
                        timeout=effective_timeout,
                        **kwargs,
                    )
                last_response = response
                if response.status_code == 429 or 500 <= response.status_code < 600:
                    if attempt < self.max_retries:
                        delay = self._retry_delay(attempt, response)
                        await response.aclose()
                        if delay > 0:
                            await asyncio.sleep(delay)
                        continue
                return response
            except (httpx.TimeoutException, httpx.TransportError) as exc:
                last_exc = exc
                if attempt < self.max_retries:
                    delay = self._retry_delay(attempt)
                    if delay > 0:
                        await asyncio.sleep(delay)
                    continue
                raise

        if last_response is not None:
            return last_response
        assert last_exc is not None
        raise last_exc

    async def get(
        self,
        url: str,
        params: dict[str, Any] | None = None,
        headers: dict[str, str] | None = None,
        timeout: float | None = None,
    ) -> httpx.Response:
        """Perform an HTTP GET request with rate limiting and retries."""
        return await self._request(
            "GET",
            url,
            params=params,
            headers=headers,
            timeout=timeout,
        )

    async def post(
        self,
        url: str,
        data: Any = None,
        json: Any = None,
        headers: dict[str, str] | None = None,
        auth: Any = None,
        timeout: float | None = None,
    ) -> httpx.Response:
        """Perform an HTTP POST request with rate limiting and retries."""
        return await self._request(
            "POST",
            url,
            data=data,
            json=json,
            headers=headers,
            auth=auth,
            timeout=timeout,
        )

    async def get_json(
        self,
        url: str,
        params: dict[str, Any] | None = None,
        headers: dict[str, str] | None = None,
        timeout: float | None = None,
    ) -> Any:
        """Perform an HTTP GET request, raise for status, and decode JSON."""
        response = await self.get(url, params=params, headers=headers, timeout=timeout)
        response.raise_for_status()
        return response.json()


__all__ = ["AsyncRateLimitedClient"]
