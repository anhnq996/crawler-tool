---
# Quy ước thư mục ảnh theo từng bài viết (<slug>):
# 1. Tạo thư mục ảnh riêng: studio-web/content/images/<slug-bai-viet>/
# 2. Lưu các ảnh (.webp / .png / .jpg / .avif) vào thư mục đó, ví dụ:
#    studio-web/content/images/<slug-bai-viet>/cover.webp
#    studio-web/content/images/<slug-bai-viet>/step-1.webp
# 3. Đổi tên file này thành <slug-bai-viet>.md (bỏ dấu `_`), xóa `draft: true`, rồi chạy:
#    ./studio-web/scripts/publish-posts.sh

title: "Tiêu đề hiển thị trên trang chủ và thẻ H1"
seoTitle: "Title SEO trên Google (tùy chọn, mặc định lấy theo title)"
excerpt: "Mô tả ngắn 1-2 câu hiển thị ngoài trang /blog và trang chủ."
seoDescription: "Meta description chuẩn SEO (140-160 ký tự, tùy chọn)."
category: "Money" # Ví dụ: Health | Money | Style | Productivity
app: "kanso" # Chọn: pulselog | closetcraft | kanso
date: "2026-12-10" # Định dạng YYYY-MM-DD (bài mới nhất lên đầu)
readTime: "5 min read" # Tùy chọn, để trống hệ thống tự tính theo số từ
draft: true

# Ảnh bìa + og:image (tùy chọn). Có thể ghi đầy đủ "/blog-images/<slug>/cover.webp" hoặc rút gọn "cover.webp"
coverImage: "cover.webp"
coverAlt: "Mô tả ảnh bìa chuẩn SEO"

intro: "Đoạn mở bài (lead paragraph) hiển thị ngay dưới tiêu đề H1."

# Khối quảng bá app ở cuối phần nội dung (tùy chọn, có thể xóa nếu không cần)
inlineCta:
  title: "Tiêu đề hộp giới thiệu app"
  body: "Mô tả ngắn về cách app giải quyết vấn đề trong bài."
  toolLabel: "Dùng thử công cụ miễn phí"
  toolHref: "/tools/subscription-cost-calculator"

# Danh sách FAQ (tùy chọn, tự động sinh FAQPage JSON-LD chuẩn SEO)
faq:
  - q: "Câu hỏi thường gặp số 1?"
    a: "Câu trả lời rõ ràng, ngắn gọn."
---

## Tiêu đề mục chính 1 (tự động lên Mục lục bên trái)

Viết nội dung bài viết bằng Markdown chuẩn tại đây.

Chèn ảnh trong bài (ghi đường dẫn đầy đủ hoặc chỉ tên file đều tự động map vào `/blog-images/<slug>/`):

![Mô tả ảnh chuẩn SEO](/blog-images/<slug-bai-viet>/step-1.webp "Chú thích hiển thị dưới ảnh (tùy chọn)")

- Gạch đầu dòng 1
- Gạch đầu dòng 2

> **Practical tip:** Đoạn ghi chú nổi bật (blockquote) sẽ hiển thị thành thẻ bo góc màu trắng.

## Tiêu đề mục chính 2

Nội dung tiếp theo...
