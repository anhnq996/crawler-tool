import Foundation

public enum ServiceCatalog {
    public static let standardWebSteps: [String] = [
        "Open the official subscription page using the link above and sign in to your account.",
        "Go to Account, Billing, or Plan Settings and locate your active membership.",
        "Select Cancel Membership or Turn Off Auto-Renew and confirm until you see an end date."
    ]

    public static let appleSubscriptionSteps: [String] = [
        "Open Apple Subscriptions directly via the link above (or Settings > Apple Account > Subscriptions).",
        "Select the subscription from your active list and tap Cancel Subscription or Cancel Free Trial.",
        "Cancel at least 24 hours before the renewal date to avoid being charged for the next period."
    ]

    public static let googlePlaySteps: [String] = [
        "Open Google Play Subscriptions via the link above and sign in to the Google account used for billing.",
        "Select the subscription, tap Manage, and choose Cancel Subscription.",
        "Cancel at least 24 hours before the renewal date to avoid being charged for the next period."
    ]

    public static let carrierSteps: [String] = [
        "Open your mobile carrier or bundle provider app and navigate to Active Add-Ons or Subscriptions.",
        "Select the plan you want to stop and choose Unsubscribe or Disable Auto-Renew.",
        "Save the confirmation SMS or reference number for your billing records."
    ]

    public static let all: [ServiceTemplate] = [
        // MARK: - Streaming (Global & US)
        ServiceTemplate(
            id: "netflix",
            name: "Netflix",
            aliases: ["netflix.com", "netflix inc"],
            category: .streaming,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.netflix.com/cancelplan",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "play.tv.fill",
            brandColorHex: "#E50914"
        ),
        ServiceTemplate(
            id: "disney-plus",
            name: "Disney+",
            aliases: ["disney plus", "disneyplus"],
            category: .streaming,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.disneyplus.com/account",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "sparkles.tv.fill",
            brandColorHex: "#113CCF"
        ),
        ServiceTemplate(
            id: "youtube-premium",
            name: "YouTube Premium",
            aliases: ["youtube", "yt premium", "google youtube"],
            category: .streaming,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.youtube.com/paid_memberships",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "play.rectangle.fill",
            brandColorHex: "#FF0000"
        ),
        ServiceTemplate(
            id: "amazon-prime",
            name: "Amazon Prime",
            aliases: ["prime video", "amzn prime", "amazon.com prime"],
            category: .streaming,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.amazon.com/mc/pipelines/cancellation",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "shippingbox.fill",
            brandColorHex: "#00A8E1"
        ),
        ServiceTemplate(
            id: "apple-tv-plus",
            name: "Apple TV+",
            aliases: ["apple tv", "appletv"],
            category: .streaming,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .appleAppStore,
            manageURLString: "https://apps.apple.com/account/subscriptions",
            cancelStepKeys: appleSubscriptionSteps,
            iconSymbol: "tv.fill",
            brandColorHex: "#1C1C1E"
        ),
        ServiceTemplate(
            id: "max",
            name: "Max",
            aliases: ["hbo max", "hbo", "warner max"],
            category: .streaming,
            regions: ["US", "EU", "LATAM", "GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://play.max.com/settings/subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "film.fill",
            brandColorHex: "#002BE7"
        ),
        ServiceTemplate(
            id: "hulu",
            name: "Hulu",
            aliases: ["hulu.com", "hulu llc"],
            category: .streaming,
            regions: ["US"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "USD",
            manageURLString: "https://secure.hulu.com/account",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "play.circle.fill",
            brandColorHex: "#1CE783"
        ),
        ServiceTemplate(
            id: "paramount-plus",
            name: "Paramount+",
            aliases: ["paramount plus", "paramountplus"],
            category: .streaming,
            regions: ["US", "GB", "CA", "AU", "EU"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.paramountplus.com/account/",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "mountain.2.fill",
            brandColorHex: "#0064FF"
        ),
        ServiceTemplate(
            id: "crunchyroll",
            name: "Crunchyroll",
            aliases: ["crunchyroll.com"],
            category: .streaming,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.crunchyroll.com/account/membership",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "flame.fill",
            brandColorHex: "#F47521"
        ),
        ServiceTemplate(
            id: "peacock",
            name: "Peacock",
            aliases: ["peacocktv", "nbc peacock"],
            category: .streaming,
            regions: ["US"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "USD",
            manageURLString: "https://www.peacocktv.com/account/plans",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "tv.circle.fill",
            brandColorHex: "#0F172A"
        ),

        // MARK: - Music & Audio
        ServiceTemplate(
            id: "spotify",
            name: "Spotify",
            aliases: ["spotify premium", "spotify ab", "spotify.com"],
            category: .music,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.spotify.com/account/subscription/",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "music.note",
            brandColorHex: "#1DB954"
        ),
        ServiceTemplate(
            id: "apple-music",
            name: "Apple Music",
            aliases: ["apple music individual", "apple music family"],
            category: .music,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .appleAppStore,
            manageURLString: "https://apps.apple.com/account/subscriptions",
            cancelStepKeys: appleSubscriptionSteps,
            iconSymbol: "music.quarternote.3",
            brandColorHex: "#FA243C"
        ),
        ServiceTemplate(
            id: "audible",
            name: "Audible",
            aliases: ["audible.com", "amazon audible"],
            category: .music,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.audible.com/account/overview",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "headphones",
            brandColorHex: "#F7991C"
        ),
        ServiceTemplate(
            id: "tidal",
            name: "TIDAL",
            aliases: ["tidal hifi", "tidal.com"],
            category: .music,
            regions: ["US", "GB", "EU", "GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://account.tidal.com/subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "waveform",
            brandColorHex: "#111827"
        ),
        ServiceTemplate(
            id: "deezer",
            name: "Deezer",
            aliases: ["deezer premium", "deezer.com"],
            category: .music,
            regions: ["FR", "DE", "GB", "BR", "EU", "GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.deezer.com/account/subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "hifispeaker.fill",
            brandColorHex: "#A238FF"
        ),

        // MARK: - AI & Productivity
        ServiceTemplate(
            id: "chatgpt-plus",
            name: "ChatGPT Plus",
            aliases: ["openai", "chatgpt", "openai *chatgpt", "chatgpt pro"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://chatgpt.com/#settings/Subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "sparkles",
            brandColorHex: "#10A37F"
        ),
        ServiceTemplate(
            id: "claude-pro",
            name: "Claude Pro",
            aliases: ["anthropic", "claude", "claude.ai", "claude max"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://claude.ai/settings/billing",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "brain.head.profile",
            brandColorHex: "#D97757"
        ),
        ServiceTemplate(
            id: "perplexity-pro",
            name: "Perplexity Pro",
            aliases: ["perplexity", "perplexity.ai"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.perplexity.ai/settings/account",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "magnifyingglass.circle.fill",
            brandColorHex: "#20808D"
        ),
        ServiceTemplate(
            id: "cursor-pro",
            name: "Cursor Pro",
            aliases: ["cursor", "anysphere", "cursor.com"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.cursor.com/settings",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "chevron.left.forwardslash.chevron.right",
            brandColorHex: "#1E293B"
        ),
        ServiceTemplate(
            id: "github-copilot",
            name: "GitHub Copilot",
            aliases: ["github", "github.com", "copilot"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://github.com/settings/billing/summary",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "terminal.fill",
            brandColorHex: "#24292F"
        ),
        ServiceTemplate(
            id: "midjourney",
            name: "Midjourney",
            aliases: ["midjourney.com", "midjourney inc"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.midjourney.com/account",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "wand.and.stars",
            brandColorHex: "#312E81"
        ),
        ServiceTemplate(
            id: "elevenlabs",
            name: "ElevenLabs",
            aliases: ["elevenlabs", "eleven labs", "eleven labs inc"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "USD",
            manageURLString: "https://elevenlabs.io/app/subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "waveform.circle.fill",
            brandColorHex: "#111827"
        ),
        ServiceTemplate(
            id: "adobe-cc",
            name: "Adobe Creative Cloud",
            aliases: ["adobe", "photoshop", "lightroom", "adobe.com"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://account.adobe.com/plans",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "paintbrush.pointed.fill",
            brandColorHex: "#DA1F26"
        ),
        ServiceTemplate(
            id: "figma",
            name: "Figma",
            aliases: ["figma.com", "figma pro"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.figma.com/settings",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "square.on.circle.fill",
            brandColorHex: "#7C3AED"
        ),
        ServiceTemplate(
            id: "notion",
            name: "Notion",
            aliases: ["notion.so", "notion plus", "notion labs"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.notion.so/my-account",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "doc.text.fill",
            brandColorHex: "#1F2937"
        ),
        ServiceTemplate(
            id: "canva-pro",
            name: "Canva Pro",
            aliases: ["canva", "canva.com"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.canva.com/settings/billing-and-teams",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "rectangle.3.group.fill",
            brandColorHex: "#00C4CC"
        ),
        ServiceTemplate(
            id: "microsoft-365",
            name: "Microsoft 365",
            aliases: ["office 365", "microsoft", "onedrive"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .yearly,
            defaultPlatform: .directWeb,
            manageURLString: "https://account.microsoft.com/services/",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "square.grid.2x2.fill",
            brandColorHex: "#0078D4"
        ),
        ServiceTemplate(
            id: "linkedin-premium",
            name: "LinkedIn Premium",
            aliases: ["linkedin", "linkedin.com"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.linkedin.com/mypreferences/d/manage-subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "briefcase.fill",
            brandColorHex: "#0A66C2"
        ),
        ServiceTemplate(
            id: "zoom",
            name: "Zoom Workplace",
            aliases: ["zoom", "zoom.us", "zoom pro"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://zoom.us/account/billing",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "video.fill",
            brandColorHex: "#2D8CFF"
        ),
        ServiceTemplate(
            id: "slack",
            name: "Slack Pro",
            aliases: ["slack", "slack.com"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://slack.com/intl/en-us/help/articles/218915077",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "number.square.fill",
            brandColorHex: "#4A154B"
        ),
        ServiceTemplate(
            id: "raycast-pro",
            name: "Raycast Pro",
            aliases: ["raycast", "raycast.com"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://ray.so/billing",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "bolt.fill",
            brandColorHex: "#FF6363"
        ),
        ServiceTemplate(
            id: "todoist",
            name: "Todoist Pro",
            aliases: ["todoist", "doist"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .yearly,
            defaultPlatform: .directWeb,
            manageURLString: "https://app.todoist.com/app/settings/subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "checkmark.circle.fill",
            brandColorHex: "#E44332"
        ),
        ServiceTemplate(
            id: "setapp",
            name: "Setapp",
            aliases: ["setapp.com", "macpaw setapp"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://my.setapp.com/subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "app.badge.fill",
            brandColorHex: "#374151"
        ),
        ServiceTemplate(
            id: "linear",
            name: "Linear",
            aliases: ["linear.app"],
            category: .aiProductivity,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://linear.app/settings/billing",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "line.3.horizontal.decrease.circle.fill",
            brandColorHex: "#5E6AD2"
        ),

        // MARK: - Cloud & Storage
        ServiceTemplate(
            id: "icloud-plus",
            name: "iCloud+",
            aliases: ["icloud", "apple icloud", "icloud storage"],
            category: .cloudStorage,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .appleAppStore,
            manageURLString: "https://apps.apple.com/account/subscriptions",
            cancelStepKeys: appleSubscriptionSteps,
            iconSymbol: "icloud.fill",
            brandColorHex: "#007AFF"
        ),
        ServiceTemplate(
            id: "apple-one",
            name: "Apple One",
            aliases: ["apple one family", "apple one premier"],
            category: .cloudStorage,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .appleAppStore,
            manageURLString: "https://apps.apple.com/account/subscriptions",
            cancelStepKeys: appleSubscriptionSteps,
            iconSymbol: "apple.logo",
            brandColorHex: "#1D1D1F"
        ),
        ServiceTemplate(
            id: "google-one",
            name: "Google One",
            aliases: ["google storage", "google drive", "google ai pro"],
            category: .cloudStorage,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://one.google.com/settings",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "externaldrive.badge.icloud",
            brandColorHex: "#1A73E8"
        ),
        ServiceTemplate(
            id: "dropbox",
            name: "Dropbox Plus",
            aliases: ["dropbox", "dropbox.com"],
            category: .cloudStorage,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.dropbox.com/account/plan",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "tray.full.fill",
            brandColorHex: "#0061FF"
        ),
        ServiceTemplate(
            id: "1password",
            name: "1Password",
            aliases: ["1password.com", "agilebits"],
            category: .cloudStorage,
            regions: ["GLOBAL"],
            defaultCycle: .yearly,
            defaultPlatform: .directWeb,
            manageURLString: "https://my.1password.com/billing",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "key.fill",
            brandColorHex: "#0572EC"
        ),
        ServiceTemplate(
            id: "proton",
            name: "Proton Unlimited",
            aliases: ["protonmail", "proton vpn", "proton.me"],
            category: .cloudStorage,
            regions: ["GLOBAL", "CH", "EU"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://account.proton.me/u/0/mail/dashboard",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "lock.shield.fill",
            brandColorHex: "#6D4AFF"
        ),
        ServiceTemplate(
            id: "nordvpn",
            name: "NordVPN",
            aliases: ["nord security", "nordvpn.com"],
            category: .utilitiesTelecom,
            regions: ["GLOBAL"],
            defaultCycle: .yearly,
            defaultPlatform: .directWeb,
            manageURLString: "https://my.nordaccount.com/billing/subscriptions/",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "shield.lefthalf.filled",
            brandColorHex: "#4687FF"
        ),

        // MARK: - Gaming
        ServiceTemplate(
            id: "playstation-plus",
            name: "PlayStation Plus",
            aliases: ["ps plus", "psn", "sony playstation"],
            category: .gaming,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.playstation.com/acct/management",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "gamecontroller.fill",
            brandColorHex: "#003791"
        ),
        ServiceTemplate(
            id: "xbox-game-pass",
            name: "Xbox Game Pass",
            aliases: ["xbox", "game pass ultimate", "microsoft xbox"],
            category: .gaming,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://account.microsoft.com/services/",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "dpad.fill",
            brandColorHex: "#107C10"
        ),
        ServiceTemplate(
            id: "nintendo-switch-online",
            name: "Nintendo Switch Online",
            aliases: ["nintendo", "nintendo eshop"],
            category: .gaming,
            regions: ["GLOBAL"],
            defaultCycle: .yearly,
            defaultPlatform: .directWeb,
            manageURLString: "https://accounts.nintendo.com/shop/subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "arcade.stick.console.fill",
            brandColorHex: "#E60012"
        ),
        ServiceTemplate(
            id: "apple-arcade",
            name: "Apple Arcade",
            aliases: ["arcade"],
            category: .gaming,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .appleAppStore,
            manageURLString: "https://apps.apple.com/account/subscriptions",
            cancelStepKeys: appleSubscriptionSteps,
            iconSymbol: "joystick.fill",
            brandColorHex: "#FF5E3A"
        ),

        // MARK: - News, Reading & Education
        ServiceTemplate(
            id: "nytimes",
            name: "The New York Times",
            aliases: ["nyt", "nytimes.com", "ny times"],
            category: .newsReading,
            regions: ["US", "GB", "GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://myaccount.nytimes.com/seg/subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "newspaper.fill",
            brandColorHex: "#111111"
        ),
        ServiceTemplate(
            id: "medium",
            name: "Medium",
            aliases: ["medium.com"],
            category: .newsReading,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://medium.com/me/settings/membership",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "book.closed.fill",
            brandColorHex: "#0F172A"
        ),
        ServiceTemplate(
            id: "kindle-unlimited",
            name: "Kindle Unlimited",
            aliases: ["amazon kindle", "kindle"],
            category: .newsReading,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.amazon.com/kindle-dbs/hz/my-items",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "book.fill",
            brandColorHex: "#FF9900"
        ),
        ServiceTemplate(
            id: "readwise",
            name: "Readwise",
            aliases: ["readwise.io", "readwise reader"],
            category: .newsReading,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://readwise.io/accounts/subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "highlighter",
            brandColorHex: "#1D4ED8"
        ),
        ServiceTemplate(
            id: "duolingo",
            name: "Super Duolingo",
            aliases: ["duolingo", "duolingo max", "duolingo plus"],
            category: .education,
            regions: ["GLOBAL"],
            defaultCycle: .yearly,
            defaultPlatform: .appleAppStore,
            manageURLString: "https://apps.apple.com/account/subscriptions",
            cancelStepKeys: appleSubscriptionSteps,
            iconSymbol: "graduationcap.fill",
            brandColorHex: "#58CC02"
        ),
        ServiceTemplate(
            id: "coursera-plus",
            name: "Coursera Plus",
            aliases: ["coursera", "coursera.org"],
            category: .education,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.coursera.org/my-purchases",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "books.vertical.fill",
            brandColorHex: "#0056D2"
        ),

        // MARK: - Health & Fitness
        ServiceTemplate(
            id: "strava",
            name: "Strava",
            aliases: ["strava.com", "strava summit"],
            category: .healthFitness,
            regions: ["GLOBAL"],
            defaultCycle: .yearly,
            defaultPlatform: .appleAppStore,
            manageURLString: "https://www.strava.com/settings/account",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "figure.run",
            brandColorHex: "#FC4C02"
        ),
        ServiceTemplate(
            id: "calm",
            name: "Calm",
            aliases: ["calm.com", "calm premium"],
            category: .healthFitness,
            regions: ["GLOBAL"],
            defaultCycle: .yearly,
            defaultPlatform: .appleAppStore,
            manageURLString: "https://www.calm.com/profile/manage-subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "moon.stars.fill",
            brandColorHex: "#2563EB"
        ),
        ServiceTemplate(
            id: "headspace",
            name: "Headspace",
            aliases: ["headspace.com"],
            category: .healthFitness,
            regions: ["GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .appleAppStore,
            manageURLString: "https://www.headspace.com/subscription/manage",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "sun.max.fill",
            brandColorHex: "#F47D31"
        ),
        ServiceTemplate(
            id: "apple-fitness-plus",
            name: "Apple Fitness+",
            aliases: ["fitness+", "apple fitness"],
            category: .healthFitness,
            regions: ["US", "GB", "CA", "AU", "EU", "GLOBAL"],
            defaultCycle: .monthly,
            defaultPlatform: .appleAppStore,
            manageURLString: "https://apps.apple.com/account/subscriptions",
            cancelStepKeys: appleSubscriptionSteps,
            iconSymbol: "figure.strengthtraining.traditional",
            brandColorHex: "#84CC16"
        ),

        // MARK: - Japan (JP) Regional
        ServiceTemplate(
            id: "unext-jp",
            name: "U-NEXT",
            aliases: ["unext", "u-next.jp"],
            category: .streaming,
            regions: ["JP"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "JPY",
            manageURLString: "https://account.unext.jp/account/contract",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "play.tv.fill",
            brandColorHex: "#0F172A"
        ),
        ServiceTemplate(
            id: "line-music-jp",
            name: "LINE MUSIC",
            aliases: ["linemusic", "line music"],
            category: .music,
            regions: ["JP"],
            defaultCycle: .monthly,
            defaultPlatform: .appleAppStore,
            defaultCurrency: "JPY",
            manageURLString: "https://store.line.me/",
            cancelStepKeys: appleSubscriptionSteps,
            iconSymbol: "music.note",
            brandColorHex: "#06C755"
        ),
        ServiceTemplate(
            id: "danime-jp",
            name: "dAnime Store",
            aliases: ["dアニメストア", "danime", "docomo anime"],
            category: .streaming,
            regions: ["JP"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "JPY",
            manageURLString: "https://animestore.docomo.ne.jp/animestore/cf_cancel",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "sparkles.tv.fill",
            brandColorHex: "#EC4899"
        ),
        ServiceTemplate(
            id: "abema-jp",
            name: "ABEMA Premium",
            aliases: ["abema", "abema.tv"],
            category: .streaming,
            regions: ["JP"],
            defaultCycle: .monthly,
            defaultPlatform: .appleAppStore,
            defaultCurrency: "JPY",
            manageURLString: "https://abema.tv/about/premium",
            cancelStepKeys: appleSubscriptionSteps,
            iconSymbol: "tv.fill",
            brandColorHex: "#10B981"
        ),

        // MARK: - South Korea (KR) Regional
        ServiceTemplate(
            id: "coupang-wow-kr",
            name: "Coupang Wow",
            aliases: ["쿠팡 와우", "coupang", "coupang play"],
            category: .utilitiesTelecom,
            regions: ["KR"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "KRW",
            manageURLString: "https://mc.coupang.com/ssr/desktop/my/wow-membership",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "shippingbox.fill",
            brandColorHex: "#E31937"
        ),
        ServiceTemplate(
            id: "melon-kr",
            name: "Melon",
            aliases: ["멜론", "melon.com"],
            category: .music,
            regions: ["KR"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "KRW",
            manageURLString: "https://www.melon.com/buy/pamphlet/all.htm",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "music.note.list",
            brandColorHex: "#00CD3C"
        ),
        ServiceTemplate(
            id: "naver-plus-kr",
            name: "Naver Plus",
            aliases: ["네이버 플러스", "naver membership"],
            category: .utilitiesTelecom,
            regions: ["KR"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "KRW",
            manageURLString: "https://nid.naver.com/membership/my",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "plus.circle.fill",
            brandColorHex: "#03C75A"
        ),
        ServiceTemplate(
            id: "tving-kr",
            name: "TVING",
            aliases: ["티빙", "tving.com"],
            category: .streaming,
            regions: ["KR"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "KRW",
            manageURLString: "https://www.tving.com/my/pass",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "play.tv.fill",
            brandColorHex: "#FF153C"
        ),

        // MARK: - Vietnam (VN) Regional
        ServiceTemplate(
            id: "vieon-vn",
            name: "VieON",
            aliases: ["vieon.vn", "vieon vip"],
            category: .streaming,
            regions: ["VN"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "VND",
            manageURLString: "https://vieon.vn/tai-khoan/",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "play.tv.fill",
            brandColorHex: "#16A34A"
        ),
        ServiceTemplate(
            id: "fpt-play-vn",
            name: "FPT Play",
            aliases: ["fptplay", "fpt play vip"],
            category: .streaming,
            regions: ["VN"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "VND",
            manageURLString: "https://fptplay.vn/tai-khoan",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "tv.fill",
            brandColorHex: "#F97316"
        ),
        ServiceTemplate(
            id: "zing-mp3-vn",
            name: "Zing MP3 Plus",
            aliases: ["zing mp3", "zingmp3"],
            category: .music,
            regions: ["VN"],
            defaultCycle: .monthly,
            defaultPlatform: .appleAppStore,
            defaultCurrency: "VND",
            manageURLString: "https://zingmp3.vn/",
            cancelStepKeys: appleSubscriptionSteps,
            iconSymbol: "music.note",
            brandColorHex: "#7C3AED"
        ),
        ServiceTemplate(
            id: "grab-unlimited-sea",
            name: "GrabUnlimited",
            aliases: ["grab", "grab unlimited"],
            category: .utilitiesTelecom,
            regions: ["VN", "SG", "MY", "TH", "ID", "PH"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://help.grab.com/",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "car.fill",
            brandColorHex: "#00B14F"
        ),

        // MARK: - Europe / UK / Taiwan / Thailand / Indonesia
        ServiceTemplate(
            id: "dazn-eu",
            name: "DAZN",
            aliases: ["dazn.com"],
            category: .streaming,
            regions: ["DE", "IT", "ES", "GB", "JP", "EU"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.dazn.com/myaccount/subscription",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "sportscourt.fill",
            brandColorHex: "#0C161C"
        ),
        ServiceTemplate(
            id: "sky-uk",
            name: "NOW / Sky",
            aliases: ["sky", "now tv", "wow tv"],
            category: .streaming,
            regions: ["GB", "DE", "IT", "EU"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://www.nowtv.com/my-account/manage-membership",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "tv.and.mediabox",
            brandColorHex: "#0072C9"
        ),
        ServiceTemplate(
            id: "deliveroo-plus-eu",
            name: "Deliveroo Plus",
            aliases: ["deliveroo"],
            category: .utilitiesTelecom,
            regions: ["GB", "FR", "IT", "BE", "NL", "EU"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            manageURLString: "https://deliveroo.co.uk/account/plus",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "bag.fill",
            brandColorHex: "#00CCBC"
        ),
        ServiceTemplate(
            id: "kkbox-tw",
            name: "KKBOX",
            aliases: ["kkbox.com"],
            category: .music,
            regions: ["TW", "HK", "SG", "JP"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "TWD",
            manageURLString: "https://ssl.kkbox.com/billing/",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "headphones.circle.fill",
            brandColorHex: "#00AED8"
        ),
        ServiceTemplate(
            id: "trueid-th",
            name: "TrueID+",
            aliases: ["trueid", "true id"],
            category: .streaming,
            regions: ["TH"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "THB",
            manageURLString: "https://www.trueid.net/",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "play.tv.fill",
            brandColorHex: "#E11D48"
        ),
        ServiceTemplate(
            id: "vidio-id",
            name: "Vidio Premier",
            aliases: ["vidio", "vidio.com"],
            category: .streaming,
            regions: ["ID"],
            defaultCycle: .monthly,
            defaultPlatform: .directWeb,
            defaultCurrency: "IDR",
            manageURLString: "https://www.vidio.com/dashboard/subscriptions",
            cancelStepKeys: standardWebSteps,
            iconSymbol: "play.tv.fill",
            brandColorHex: "#ED203D"
        ),
        ServiceTemplate(
            id: "telkomsel-id",
            name: "MyTelkomsel Add-On",
            aliases: ["telkomsel", "mytelkomsel"],
            category: .utilitiesTelecom,
            regions: ["ID"],
            defaultCycle: .monthly,
            defaultPlatform: .carrier,
            defaultCurrency: "IDR",
            manageURLString: "https://www.telkomsel.com/",
            cancelStepKeys: carrierSteps,
            iconSymbol: "antenna.radiowaves.left.and.right",
            brandColorHex: "#DC2626"
        )
    ]

    public static func sortedForCurrentRegion(_ locale: Locale = L10n.activeLocale) -> [ServiceTemplate] {
        let regionCode = locale.region?.identifier.uppercased() ?? "US"
        let euCountries: Set<String> = [
            "DE", "FR", "ES", "IT", "NL", "PL", "SE", "DK", "NO", "FI", "CZ", "PT", "AT", "BE", "IE", "CH"
        ]
        return all.sorted { lhs, rhs in
            let lhsLocal = lhs.regions.contains(regionCode)
            let rhsLocal = rhs.regions.contains(regionCode)
            if lhsLocal != rhsLocal { return lhsLocal }

            let lhsEU = euCountries.contains(regionCode) && lhs.regions.contains("EU")
            let rhsEU = euCountries.contains(regionCode) && rhs.regions.contains("EU")
            if lhsEU != rhsEU { return lhsEU }

            let lhsGlobal = lhs.regions.contains("GLOBAL")
            let rhsGlobal = rhs.regions.contains("GLOBAL")
            if lhsGlobal != rhsGlobal { return lhsGlobal }

            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    public static func search(_ query: String, locale: Locale = L10n.activeLocale) -> [ServiceTemplate] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let sorted = sortedForCurrentRegion(locale)
        guard !trimmed.isEmpty else { return sorted }

        let lowered = trimmed.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: locale)
        return sorted.filter { template in
            let nameMatch = template.name
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: locale)
                .contains(lowered)
            if nameMatch { return true }

            let aliasMatch = template.aliases.contains { alias in
                alias.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: locale)
                    .contains(lowered)
            }
            if aliasMatch { return true }

            let categoryKeyMatch = template.category.localizedTitleKey
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: locale)
                .contains(lowered)
            if categoryKeyMatch { return true }

            return L10n.tr(template.category.localizedTitleKey, locale: locale)
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: locale)
                .contains(lowered)
        }
    }

    public static func localizedSteps(for platform: BillingPlatform, locale: Locale = L10n.activeLocale) -> [String] {
        let keys: [String]
        switch platform {
        case .appleAppStore:
            keys = appleSubscriptionSteps
        case .googlePlay:
            keys = googlePlaySteps
        case .carrier:
            keys = carrierSteps
        case .directWeb, .other:
            keys = standardWebSteps
        }
        return keys.map { L10n.tr($0, locale: locale) }
    }

    public static func template(byID id: String?) -> ServiceTemplate? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }

    public static func matchTemplate(forMerchantLine line: String) -> ServiceTemplate? {
        let normalized = line
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }

        // Prefer longer exact/substring name or alias match to avoid false positives
        var bestMatch: (template: ServiceTemplate, score: Int)?
        for template in all {
            let candidates = [template.name] + template.aliases
            for candidate in candidates {
                let normCandidate = candidate.folding(
                    options: [.diacriticInsensitive, .caseInsensitive],
                    locale: Locale(identifier: "en_US_POSIX")
                )
                guard normCandidate.count >= 3 else { continue }
                if normalized == normCandidate {
                    let score = 100 + normCandidate.count
                    if bestMatch == nil || score > bestMatch!.score {
                        bestMatch = (template, score)
                    }
                } else if normCandidate.count <= 4 {
                    // Short aliases ("max", "sky", "nyt", "hbo", "psn", "grab", "zoom") must match on word boundaries,
                    // and 3-char generic words like "max"/"sky" must start the line (avoiding "iPhone 15 Pro Max").
                    let escaped = NSRegularExpression.escapedPattern(for: normCandidate)
                    let pattern = normCandidate.count <= 3
                        ? "^\(escaped)(?![\\p{L}\\p{N}])"
                        : "(?<![\\p{L}\\p{N}])\(escaped)(?![\\p{L}\\p{N}])"
                    if normalized.range(of: pattern, options: .regularExpression) != nil {
                        let score = 50 + normCandidate.count
                        if bestMatch == nil || score > bestMatch!.score {
                            bestMatch = (template, score)
                        }
                    }
                } else if normalized.contains(normCandidate) {
                    let score = 50 + normCandidate.count
                    if bestMatch == nil || score > bestMatch!.score {
                        bestMatch = (template, score)
                    }
                }
            }
        }
        return bestMatch?.template
    }
}
