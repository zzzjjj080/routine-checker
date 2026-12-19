import Foundation

/// リンクの行き先。ボタンの見た目（YouTube なら赤い再生マークなど）を決める。
/// アドレスの文字だけで決める（アプリは通信しないので、ページのアイコンは取りに行かない）。
public enum LinkKind: String, CaseIterable, Sendable {
    case youtube, instagram, tiktok, x, spotify, appleMusic, podcast, maps, amazon, web

    public init(_ url: URL) {
        let host = (url.host ?? "").lowercased()
        let path = url.path.lowercased()
        func on(_ domains: String...) -> Bool {
            domains.contains { host == $0 || host.hasSuffix("." + $0) }
        }
        if on("youtube.com", "youtu.be", "youtube-nocookie.com") { self = .youtube }
        else if on("instagram.com", "instagr.am") { self = .instagram }
        else if on("tiktok.com") { self = .tiktok }
        else if on("x.com", "twitter.com", "t.co") { self = .x }
        else if on("spotify.com", "spotify.link") { self = .spotify }
        else if on("music.apple.com") { self = .appleMusic }
        else if on("podcasts.apple.com") { self = .podcast }
        else if on("maps.apple.com", "maps.app.goo.gl") || (on("google.com", "google.co.jp") && path.hasPrefix("/maps"))
                    || (host == "goo.gl" && path.hasPrefix("/maps")) { self = .maps }
        else if on("amazon.co.jp", "amazon.com", "amzn.to", "amzn.asia") { self = .amazon }
        else { self = .web }
    }

    /// 項目の名前を書かずにアドレスだけ貼ったときの名前
    public var defaultTitle: String {
        switch self {
        case .youtube, .tiktok: return "動画"
        case .spotify, .appleMusic: return "音楽"
        case .podcast: return "ポッドキャスト"
        case .maps: return "地図"
        case .amazon: return "買い物"
        default: return "リンク"
        }
    }

    /// 読み上げ用
    public var openLabel: String {
        switch self {
        case .youtube: return "YouTube で開く"
        case .instagram: return "Instagram で開く"
        case .tiktok: return "TikTok で開く"
        case .x: return "X で開く"
        case .spotify: return "Spotify で開く"
        case .appleMusic: return "ミュージックで開く"
        case .podcast: return "ポッドキャストで開く"
        case .maps: return "地図で開く"
        case .amazon: return "Amazon で開く"
        case .web: return "リンクを開く"
        }
    }
}
