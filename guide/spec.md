# Speaking — Đặc Tả Kỹ Thuật & Data Schema Chính Thức (v1.0)

> **Trạng thái:** Đã chốt (Finalized)  
> **Tài liệu liên quan:** [app.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/guide/app.md) (Ý tưởng lõi & lộ trình) · [ui_ux.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/guide/ui_ux.md) (Hệ thống thiết kế UI/UX chuẩn) · [schema.json](file:///Users/dotuyen/workspace/mine/kkkkk-english/guide/schema.json) (JSON Schema Draft 2020-12)

---

## 1. Các Quyết Định Đã Chốt (Spec Decisions)

| Hạng mục | Quyết định v1.0 | Lý do & Tác động |
|---|---|---|
| **Phạm vi dữ liệu `seed_data.json`** | Nạp toàn bộ nguồn từ 6 file `knowledge/*.md` sau chuẩn hóa (**163 `PhraseItem`**), gắn `tier: 1` (~65 cụm lõi 80/20) và `tier: 2` (~98 cụm mở rộng). | Giữ trọn 100% kiến thức đã soạn trong `knowledge/`, đồng thời cho phép người học lọc riêng `Tier 1 (80/20)` để ôn trọng tâm trước. |
| **Xử lý mục gộp `/`** | Giữ nguyên các mục gộp ví dụ bổ ngữ (`1 node`), tách riêng **10 cặp trái nghĩa / khác nghĩa rõ ràng** thành node độc lập và khử **1 mục trùng lặp**. | Làm sắc nét các làn `perspective` (`get on` ⇄ `get off`, `get in` ⇄ `get out of`) và `contrast` (`make up for` ≠ `make it up to`, `get to` ≠ `get home`). |
| **Biểu tượng `PhraseItem.icon`** | **SF Symbols** (tên symbol chuẩn Apple, vd `"calendar.badge.clock"`). | Đồng bộ 100% Native iOS, sắc nét ở mọi cỡ chữ và cả hai chế độ Light / Dark Mode. |
| **Định dạng đáp án `QuizEngine`** | Hiển thị **dạng nguyên thể chuẩn (`PhraseItem.phrase`)** cho cả 4 lựa chọn. | Tránh lộ đáp án qua dấu hiệu chia thì/ngữ pháp trong câu, ép não nhớ đúng khung chunk gốc. |
| **Mở rộng động từ (`PUT`, `KEEP`...)** | `VerbID` dùng `struct RawRepresentable` (không khóa cứng 6 enum case) + danh mục `verbs` metadata trong Content Pack. | Import file JSON chứa động từ mới (`PUT`, `KEEP`, `GIVE`...) hoạt động mượt không cần cập nhật code app. |
| **Lưu trữ cục bộ (Persistence)** | **JSON files trong `Documents/`** cho dữ liệu học & imported packs; `UserDefaults` cho tùy chọn nhỏ (theme, TTS rate). | Gọn nhẹ, không vướng migration phức tạp, khớp trực tiếp với cơ chế Import / Export JSON. |

---

## 2. Quy Chuẩn Hóa Nguồn Dữ Liệu (`knowledge/*.md` → `seed_data.json`)

### 2.1. Tổng hợp nguồn & Biến đổi số lượng

Từ **154 mục thô** trong 6 file động từ lõi ([come.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/come.md), [get.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/get.md), [go.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/go.md), [have.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/have.md), [make.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/make.md), [take.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/take.md)), sau khử trùng (`-1`) và tách 10 cặp trái nghĩa/khác nghĩa (`+10`), kho dữ liệu chuẩn hóa gồm **163 `PhraseItem`**:

| Động từ | Raw (`knowledge/`) | Biến đổi | Chuẩn hóa (v1) | `tier: 1` (dự kiến) | `vIngTrap: true` |
|---|---:|---|---:|---:|---:|
| `COME` | 24 | Giữ nguyên | **24** | ~10 | 2 |
| `GET` | 24 | `+6` tách cặp | **30** | ~12 | 3 |
| `GO` | 25 | `-1` trùng, `+1` tách cặp | **25** | ~10 | 2 |
| `HAVE` | 24 | `+1` tách cặp | **25** | ~11 | 1 |
| `MAKE` | 26 | `+2` tách cặp | **28** | ~11 | 1 |
| `TAKE` | 31 | Giữ nguyên | **31** | ~11 | 0 |
| **Tổng** | **154** | **`-1`, `+10`** | **163** | **~65** | **9** |

### 2.2. Quy tắc khử trùng & Danh sách 10 cặp tách bắt buộc

1. **Khử trùng lặp (`-1`):**
   - Bỏ mục riêng `Anyway, I should get going.` ở [go.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/go.md#L7) vì trùng lõi với `get going` ở [get.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/get.md#L7). Câu cố định này được đưa trực tiếp vào `trapNote` / `example` của node `get-going`.
2. **Tách 10 cặp trái nghĩa / khác nghĩa rõ ràng (`+10`):**

| Nguồn gốc | Node A (`id` · `phrase`) | Node B (`id` · `phrase`) | Lý do tách |
|---|---|---|---|
| `get.md` L02 | `get-stuck-in-traffic` · `get stuck in traffic` | `get-lost` · `get lost` | Hai tình huống di chuyển khác nhau |
| `get.md` L03 | `get-to-place` · `get to [work / the airport]` | `get-home` · `get home` | Tách rõ bẫy `get home` không dùng `to` ([chunking.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/chunking.md#L27)) |
| `get.md` L04 | `get-on` · `get on [the bus / train / plane]` | `get-off` · `get off [the bus / train / plane]` | Cặp chiều lên/xuống (`perspective`) |
| `get.md` L05 | `get-in` · `get in [the car / taxi]` | `get-out-of` · `get out of [the car / taxi]` | Cặp chiều vào/ra + đối chiếu giới từ với `on/off` |
| `get.md` L06 | `get-tired-sick-worse` · `get tired / sick / worse` | `get-better` · `get better` | Hai cực đối lập suy giảm ↔ hồi phục |
| `get.md` L23 | `get-it` · `get it` | `dont-get-me-wrong` · `Don't get me wrong` | Động từ hiểu ý (`core`) vs khung rào trước (`fixed`) |
| `go.md` L19 | `go-up` · `go up` | `go-down` · `go down` | Cặp xu hướng tăng ↔ giảm |
| `have.md` L20 | `have-nothing-to-do-with` · `have nothing to do with [sth]` | `have-something-to-do-with` · `have something to do with [sth]` | Hai sắc thái phủ định vs nghi vấn liên quan |
| `make.md` L23 | `make-up-for` · `make up for [sth]` | `make-it-up-to` · `make it up to [sb]` | Khác cấu trúc tân ngữ (`sth` vs `sb`), bẫy phổ biến |
| `make.md` L25 | `make-a-mess` · `make a mess` | `make-the-bed-dinner` · `make the bed / dinner` | Gây bừa bộn (tiêu cực) vs làm việc nhà (tích cực) |

3. **Phân biệt hai mục đồng âm có sẵn trong `go.md`:**
   - [go.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/go.md#L11) → `go-through-tough-time` (`go through [a rough patch / a tough time]`)
   - [go.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/go.md#L15) → `go-through-documents` (`go through [emails / documents / a list]`)

### 2.3. Phân loại phụ trợ (`chunkClass`, `tier`, `vIngTrap`)

- **`chunkClass` (theo [chunking.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/chunking.md)):**
  - `core`: Collocations & Phrasal Verbs chia thì trực tiếp (đa số cụm).
  - `semi-fixed`: Khung có chỗ trống cố định đầu câu (vd `when it comes to [N / V-ing]`, `It takes [time] to [V]`, `If I had to take a guess, I'd say...`, `Do you take [credit cards / cash / Apple Pay]?`, `How's it going? / How did [sth] go?`).
  - `fixed`: Câu/cụm cố định nguyên khối (vd `Take care.`, `I'll take it!`, `Come on!`, `Don't get me wrong`, `I see where you're coming from`, `Come to think of it,`, `Don't take it personally.`, `I'll take your word for it.`, `Take your time.`).
- **`tier` (theo [80-20.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/knowledge/80-20.md)):**
  - `1`: Nhóm ~65 cụm tần suất cao nhất (80/20 B1–B2), tạo xương sống cho toàn bộ các làn chính.
  - `2`: Nhóm ~98 cụm mở rộng, nâng độ tự nhiên và độ giàu sắc thái lên B2 vững.
- **9 cụm `vIngTrap: true` bắt buộc:**
  - `when-it-comes-to`, `come-close`, `get-used-to`, `get-better-at`, `get-around-to`, `go-v-ing`, `go-on`, `have-a-hard-time`, `make-a-point`.
- **Độ phủ Spectrum Lanes & Story Chains:**
  - **100% 163 cụm đều thuộc ít nhất 1 `SpectrumLane`** (không để node mồ côi khỏi màn hình Spectrum Board; dự kiến tổ chức thành **16–20 làn** cân bằng cả 3 hình thái `scale`, `contrast`, `perspective`).
  - Tối thiểu **24 `StoryChain` 3 trạm** phủ đều cả 6 động từ làm trạm xuất phát (`>= 4` chuỗi bắt đầu cho mỗi động từ lõi) và phủ đủ 5 `LogicType`.

---

## 3. Mô Hình Dữ Liệu Chính Thức (Data Schema v1)

Schema JSON máy kiểm định được đặt tại [schema.json](file:///Users/dotuyen/workspace/mine/kkkkk-english/guide/schema.json). Dưới đây là mô hình Swift `Codable` tương ứng 1-1:

```swift
import Foundation

// MARK: - 1. Core Identifiers & Enums

/// Động từ lõi có thể mở rộng khi import Content Pack mới (PUT, KEEP, GIVE...)
struct VerbID: RawRepresentable, Codable, Hashable, Identifiable, Sendable {
    let rawValue: String
    var id: String { rawValue }

    init(rawValue: String) {
        self.rawValue = rawValue.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        self.init(rawValue: raw)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    static let get  = VerbID(rawValue: "GET")
    static let take = VerbID(rawValue: "TAKE")
    static let make = VerbID(rawValue: "MAKE")
    static let have = VerbID(rawValue: "HAVE")
    static let go   = VerbID(rawValue: "GO")
    static let come = VerbID(rawValue: "COME")

    static let coreSix: [VerbID] = [.get, .take, .make, .have, .go, .come]
}

enum PaletteColorKey: String, Codable, CaseIterable, Sendable {
    case blue, violet, orange, teal, emerald, rose, indigo, amber
}

struct VerbDefinition: Codable, Hashable, Identifiable, Sendable {
    let id: VerbID
    let label: String
    let palette: PaletteColorKey
}

enum ChunkClass: String, Codable, CaseIterable, Sendable {
    case core = "core"
    case semiFixed = "semi-fixed"
    case fixed = "fixed"
}

enum LaneShape: String, Codable, CaseIterable, Sendable {
    case scale        // Thang đo tăng tiến (có thể có điểm quay xe uturnId)
    case contrast     // 2 cột đối lập ý chí / sắc thái (≠)
    case perspective  // Cặp đổi vai / đổi chiều không gian (⇄)
}

enum LogicType: String, Codable, CaseIterable, Sendable {
    case causeEffect = "cause-effect"
    case problemSolution = "problem-solution"
    case causeResult = "cause-result"
    case contrastShift = "contrast-shift"
    case conditionOutcome = "condition-outcome"
}

// MARK: - 2. Content Entities

struct CrossExample: Codable, Hashable, Sendable {
    let logicType: LogicType
    let targetId: String          // ID cụm ôn chéo ở VerbID khác
    let clause1En: String         // Substring khớp chính xác 1 lần của cụm chính
    let clause2En: String         // Substring khớp chính xác 1 lần của cụm đích
    let fullSentenceEn: String
    let fullSentenceVi: String
}

struct PhraseItem: Codable, Identifiable, Hashable, Sendable {
    let id: String                // kebab-case, duy nhất toàn kho
    let verb: VerbID
    let phrase: String            // Dạng nguyên thể chuẩn (dùng làm đáp án Quiz)
    let chunkClass: ChunkClass    // core | semi-fixed | fixed
    let tier: Int                 // 1 = 80/20 lõi (~65), 2 = mở rộng
    let icon: String              // Tên SF Symbol hợp lệ (vd: "calendar.badge.clock")
    let nuanceTag: String         // Nhãn sắc thái ngắn (2-5 từ)
    let meaning: String           // Nghĩa tiếng Việt tự nhiên
    let trapNote: String          // Ghi chú bẫy ngữ pháp / sắc thái (rỗng "" nếu không có)
    let vIngTrap: Bool            // true nếu theo sau bắt buộc/dễ sai + V-ing
    let example: CrossExample
}

struct PerspectivePair: Codable, Hashable, Sendable {
    let a: String                 // PhraseItem.id
    let b: String                 // PhraseItem.id
    let label: String             // Nhãn quan hệ ngắn (vd: "Khách tới ⇄ Chủ mời")
}

struct SpectrumLane: Codable, Identifiable, Hashable, Sendable {
    let id: String                // kebab-case, duy nhất khi merge pack
    let shape: LaneShape
    let title: String
    let subtitle: String
    // Payload tùy theo shape:
    let items: [String]?          // Bắt buộc cho .scale (>= 2)
    let uturnId: String?          // Tùy chọn cho .scale (phải thuộc items)
    let leftTitle: String?        // Bắt buộc cho .contrast
    let rightTitle: String?       // Bắt buộc cho .contrast
    let leftIds: [String]?        // Bắt buộc cho .contrast (>= 1)
    let rightIds: [String]?       // Bắt buộc cho .contrast (>= 1)
    let pairs: [PerspectivePair]? // Bắt buộc cho .perspective (>= 1)
}

struct StoryChain: Codable, Identifiable, Hashable, Sendable {
    let id: String                // kebab-case, duy nhất
    let title: String
    let nodeIds: [String]         // Đúng 3 ID thuộc 3 VerbID khác nhau
    let links: [LogicType]        // Đúng 2 quan hệ logic nối giữa 3 trạm
    let spans: [String]           // Đúng 3 substring khớp duy nhất & không chồng lấn trong fullEn
    let fullEn: String
    let fullVi: String
}

// MARK: - 3. Root Documents (Seed / Import Pack / Backup)

struct ContentPackDocument: Codable, Identifiable, Hashable, Sendable {
    let schemaVersion: Int        // v1 = 1
    let packId: String            // kebab-case duy nhất
    let title: String
    let verbs: [VerbDefinition]?  // Khai báo màu cho động từ (bắt buộc với động từ mới ngoài coreSix)
    let phrases: [PhraseItem]
    let lanes: [SpectrumLane]
    let chains: [StoryChain]

    var id: String { packId }
}

enum ThemeMode: String, Codable, CaseIterable, Sendable {
    case system, light, dark
}

struct QuizStats: Codable, Hashable, Sendable {
    var totalSessions: Int = 0
    var bestScore: Int = 0
    var bestStreak: Int = 0
    var missedCounts: [String: Int] = [:] // PhraseItem.id -> số lần sai
}

struct AppSettings: Codable, Hashable, Sendable {
    var ttsRate: Double = 1.0             // 0.8 | 1.0 | 1.15
    var preferredVoiceId: String? = nil   // AVSpeechSynthesisVoice.identifier
    var themeMode: ThemeMode = .system
    var defaultTierFilter: Int? = nil     // nil = All, 1 = Tier 1 only
}

struct UserBackupDocument: Codable, Sendable {
    let schemaVersion: Int                // v1 = 1
    let exportedAt: Date                  // ISO-8601
    let masteredIds: [String]
    let quizStats: QuizStats
    let settings: AppSettings
    let importedPacks: [ContentPackDocument]
}
```

---

## 4. Hợp Đồng Kiểm Định Dữ Liệu (`DataValidator`)

Mọi file `seed_data.json` khi build/khởi chạy và mọi file `.json` người dùng Import đều phải vượt qua 8 luật sau. Nếu có lỗi nghiêm trọng (hard error), từ chối merge và hiển thị thông báo rõ nguyên nhân qua Toast / Inline Error Banner.

1. **Schema Version:** `schemaVersion == 1`.
2. **Định dạng & Tính duy nhất của ID:**
   - `packId`, `PhraseItem.id`, `SpectrumLane.id`, `StoryChain.id` khớp regex `^[a-z0-9]+(?:-[a-z0-9]+)*$`.
   - Không trùng lặp ID trong cùng một kho (khi merge pack import: giữ dữ liệu cũ hoặc báo rõ xung đột theo chính sách upsert pack).
3. **Toàn vẹn Liên kết Ôn Chéo (`CrossExample`):**
   - `example.targetId` phải tồn tại trong `phraseMap` (tổng hợp seed + packs đã nạp).
   - `phraseMap[example.targetId]!.verb != phrase.verb` (bắt buộc chéo sang động từ khác).
4. **An toàn Highlight & Active Recall (`Span Safety`):**
   - `clause1En` và `clause2En` không rỗng và xuất hiện **chính xác 1 lần duy nhất** (case-sensitive) trong `fullSentenceEn`.
   - Hai `Range<String.Index>` của `clause1En` và `clause2En` **không chồng lấn** nhau (`r1.upperBound <= r2.lowerBound || r2.upperBound <= r1.lowerBound`).
5. **Toàn vẹn 3 Hình thái `SpectrumLane`:**
   - `.scale`: `items` có `>= 2` phần tử, mọi ID tồn tại; nếu `uturnId != nil` thì `items.contains(uturnId)`.
   - `.contrast`: có `leftTitle`, `rightTitle` không rỗng; `leftIds.count >= 1`, `rightIds.count >= 1`; mọi ID tồn tại và không giao nhau giữa 2 cột.
   - `.perspective`: `pairs.count >= 1`; mọi cặp có `a != b`, cả `a` và `b` tồn tại, `label` không rỗng.
6. **Toàn vẹn `StoryChain` 3 Trạm:**
   - `nodeIds.count == 3`, `links.count == 2`, `spans.count == 3`.
   - Cả 3 `nodeIds` tồn tại trong `phraseMap` và có **3 `VerbID` khác nhau đôi một** (`Set(verbs).count == 3`).
   - Cả 3 `spans` đều xuất hiện **chính xác 1 lần duy nhất** trong `fullEn` và **không đôi nào chồng lấn nhau**.
7. **Giá trị Hợp lệ Cơ bản:**
   - `tier` thuộc `{1, 2}`.
   - `icon`, `phrase`, `nuanceTag`, `meaning`, `fullSentenceEn`, `fullSentenceVi` không rỗng. (Runtime iOS có fallback SF Symbol `"text.quote"` nếu tên symbol không tồn tại trên phiên bản iOS cũ).
8. **Kiểm tra Độ phủ (Warning cho Seed gốc):**
   - Kiểm tra mọi `PhraseItem` trong `seed_data.json` đều xuất hiện trong ít nhất 1 `SpectrumLane` (0 node mồ côi).

---

## 5. Đặc Tả Các Core Engines & Services

### 5.1. `SpectrumStore` (Spectrum & Spotlight Graph Engine)
- **Chỉ mục O(1):**
  - `phraseMap: [String: PhraseItem]`
  - `verbMap: [VerbID: VerbDefinition]` (mặc định 6 động từ lõi + động từ từ imported packs; fallback xoay vòng 8 màu `PaletteColorKey` nếu thiếu).
  - `laneIdsByPhrase: [String: [String]]` (phục vụ Quiz chọn nhiễu cùng làn và điều hướng).
  - `searchIndex: [String: String]` — chuỗi gộp `phrase + nuanceTag + meaning + trapNote` đã chuẩn hóa **không dấu** (`folding(options: [.diacriticInsensitive, .caseInsensitive])` + ánh xạ `đ/Đ → d`).
- **Bộ lọc đa chiều (`SpectrumFilter`):**
  - `tier: Int?` (`All` | `Tier 1 (80/20)` | `Tier 2`)
  - `verb: VerbID?`
  - `shape: LaneShape?`
  - `onlyVIngTrap: Bool`
  - `onlyUnmastered: Bool`
  - `query: String` (tìm không dấu)
- **Trạng thái Spotlight (`CardHighlightState`):**
  - `.normal` (khi chưa chọn thẻ nào và khớp bộ lọc)
  - `.selected` (thẻ đang chọn)
  - `.linkedTarget` (`targetId` của thẻ đang chọn)
  - `.dimmed` (không khớp bộ lọc hoặc không liên quan khi đang Spotlight)
- **Nhảy chéo (`jumpToPartner()`):**
  - Đổi `selectedId = current.example.targetId`, reset `isClause2Revealed = false`, dừng TTS cũ nếu đang phát, phát sự kiện `scrollToPhraseId` để `ScrollViewReader` cuộn mượt tới thẻ đích.

### 5.2. `StudioEngine` (Cross-Verb Shuffle & Active Recall Engine)
- **Hai chế độ luyện (`StudioMode`):**
  - `.twoStop`: Nguồn từ `phrases` lọc theo `startVerb`, `logicFilter`, `tierFilter` → ghép cặp `[phrase, phraseMap[phrase.example.targetId]!]`.
  - `.threeStop`: Nguồn từ `chains` lọc theo `nodeIds[0].verb == startVerb` và `links.contains(logicFilter)`.
- **Highlight & Active Recall (`AttributedString`):**
  - Tìm vị trí chính xác của từng `span` (2 span cho 2-Stop, 3 span cho 3-Stop), sắp theo vị trí xuất hiện trong câu.
  - Span đầu tiên (`index == 0`): luôn tô màu theo `VerbID` (mỏ neo ngữ cảnh).
  - Span `index >= 1`: khi `isHideMode == true` và `!revealedIndices.contains(index)`, thay bằng token tương tác `[ ??? · VERB ]` gắn URL custom `speaking://reveal/<index>` để chạm trực tiếp vào ô trống là mở riêng vế đó.
- **Shuffle:** Chọn chỉ số mới khác hiện tại (nếu tập lọc `>= 2`), xóa `revealedIndices`, dừng TTS cũ; chạy hiệu ứng roll ngắn `300ms` (bỏ qua nếu `accessibilityReduceMotion == true`).

### 5.3. `QuizEngine` (Reflex Quiz Generator — 12 Câu/Lượt)
- **Cấu trúc phiên chuẩn (12 câu):**
  - **6 câu loại 1 — Cross-Verb Completion (Ghép Vế 2):**
    - Chọn ngẫu nhiên 6 `PhraseItem` (ưu tiên nhẹ các cụm chưa `mastered` hoặc từng sai trong `missedCounts`).
    - Câu hỏi ẩn `clause2En` thành `________` trong `fullSentenceEn`, vẫn tô màu `clause1En` và hiển thị badge `logicType` + nghĩa tiếng Việt (tùy chọn gợi ý).
    - **Đáp án đúng:** `target.phrase` (dạng nguyên thể chuẩn).
    - **3 đáp án nhiễu:** Chọn ngẫu nhiên từ các `PhraseItem` khác (`id != target.id`, `id != source.id`), ưu tiên ít nhất 1 đáp án khác động từ và 1 đáp án cùng động từ đích để tránh đoán mò theo động từ.
  - **6 câu loại 2 — Nuance & V-ing Trap (Phá Bẫy):**
    - Tập nguồn ứng viên: các cụm thỏa `vIngTrap == true || !trapNote.isEmpty` hoặc thuộc làn `contrast` / `perspective`.
    - Ẩn `clause1En` thành `________` trong `fullSentenceEn`.
    - **Đáp án đúng:** `source.phrase` (dạng nguyên thể chuẩn).
    - **3 đáp án nhiễu:** Ưu tiên lấy tối đa 2–3 cụm **trong cùng `SpectrumLane`** (đặc biệt cặp đối lập `contrast` / `perspective` như `have time` vs `make time`, `come over` vs `have [sb] over`, `get on` vs `get in`), phần thiếu bù ngẫu nhiên từ kho.
- **Trường hợp kho nhỏ (Import/Filter ít hơn 12 cụm):** Tự co giãn tổng số câu `<= phrases.count` không bao giờ crash.
- **Chấm điểm & Ôn lại:** Lưu `score`, `streak`, `bestStreak`, `missedQuestions`, cập nhật `QuizStats` vào `PersistenceService` sau khi hoàn thành phiên.

### 5.4. `TTSService` (Native `AVSpeechSynthesizer`)
- Cấu hình `AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])` để **phát âm thanh ngay cả khi gạt công tắc Im lặng vật lý**.
- **Độc quyền âm thanh:** Mọi lệnh `speak(...)` đều gọi `stopSpeaking(at: .immediate)` trước khi enqueue utterance mới; mọi màn hình phát TTS đều gọi `tts.stop()` trong `.onDisappear`.
- Chọn giọng: ưu tiên `preferredVoiceId` trong settings → giọng `en-US` chất lượng `.premium` / `.enhanced` đã cài sẵn trên máy → fallback `AVSpeechSynthesisVoice(language: "en-US")`.
- Quy đổi tốc độ chuẩn:
  - `0.8x` → `AVSpeechUtteranceDefaultSpeechRate * 0.8`
  - `1.0x` → `AVSpeechUtteranceDefaultSpeechRate`
  - `1.15x` → `AVSpeechUtteranceDefaultSpeechRate * 1.15`

### 5.5. `PersistenceService` & `DataLoaderService`
- **Nguồn nạp khi khởi chạy:**
  1. Đọc `seed_data.json` từ `Bundle.main` và chạy `DataValidator`.
  2. Đọc các Content Pack đã import từ `Documents/imported_packs/*.json`, chạy `DataValidator` và merge theo thứ tự thời gian.
  3. Đọc `Documents/user_state.json` (`masteredIds`, `quizStats`) và `UserDefaults` (`AppSettings`).
- **Import Content Pack (`.fileImporter`):** Giải mã `ContentPackDocument` → kiểm định trên toàn kho gộp → lưu vào `Documents/imported_packs/<packId>.json` → hiện Toast thành công kèm số cụm/làn/chuỗi mới.
- **Export / Restore Backup (`.fileExporter` / `ShareLink`):** Đóng gói `UserBackupDocument` chuẩn ISO-8601; trước khi Restore hoặc Reset Progress, lưu bản snapshot tạm trong bộ nhớ để nút **`Undo`** trên Global Toast khôi phục ngay trong vòng 4 giây.

---

## 6. Đặc Tả UI/UX (Tuân Thủ 100% `guide/ui_ux.md`)

### 6.1. Bảng màu `DomainPalette` (8 Họ Màu Chuẩn Light + Dark)

Mọi thẻ cụm từ, pill động từ và highlight câu đều lấy từ 1 map duy nhất `VerbPalette[colorKey]` với đủ 5 token (`softBg`, `text`, `border`, `solid`, `dot`):

| Verb | `PaletteColorKey` | Light Accent | Dark Accent |
|---|---|---|---|
| `GET` | `blue` | `#2563EB` | `#60A5FA` |
| `TAKE` | `violet` | `#7C3AED` | `#A78BFA` |
| `MAKE` | `orange` | `#EA580C` | `#FB923C` |
| `HAVE` | `teal` | `#0D9488` | `#2DD4BF` |
| `GO` | `emerald` | `#059669` | `#34D399` |
| `COME` | `rose` | `#E11D48` | `#FB7185` |
| *(Mở rộng)* `PUT` / khác | `indigo` | `#4F46E5` | `#818CF8` |
| *(Mở rộng)* `KEEP` / khác | `amber` | `#D97706` | `#FBBF24` |

### 6.2. Ánh xạ Màn hình theo 5 Screen Blueprints (`ui_ux.md`)

1. **App Shell (Root):**
   - `UnifiedBottomBar` (`h = 54pt` + safe area, 3 tab: `Spectrum`, `Studio`, `Quiz` + nút `Settings` ở Dock desktop/header mobile).
   - Preserved Tab State + Double-Tap-to-Root (`<= 0.45s`) + `ResettableScrollView` tự cuộn đầu trang khi đổi bộ lọc.
   - Global Toast Layer (`z-50`, cách đáy trên Bottom Bar `66pt`, tự ẩn sau 4s, hỗ trợ Error + Undo).
2. **Tab 1 — Spectrum (`Blueprint 2 + Blueprint 3`):**
   - `FrostedHeaderBar`: Tiêu đề `Spectrum` + bộ đếm `mastered/total` (`monospacedDigit`) + `IconActionButton` kính lúp mở `ExpandableSearchBar` + `IconActionButton` mở `Settings`.
   - `FilterPillStrip` tự căn giữa: `All`, `80/20` (`Tier 1`), các pill `VerbID`, và quick filters (`V-ing`, `Scale`, `Contrast`, `Perspective`).
   - 3 Card layout theo `LaneShape` (`scale` với mũi tên tiến độ & badge U-Turn nếu có; `contrast` 2 cột phân tách `≠`; `perspective` danh sách cặp đối ứng `⇄`).
   - **Spotlight Inspector:** Mobile dùng Bottom Sheet kéo đóng được (hoặc sticky Story Flow bar); iPad/Desktop dùng Side Drawer bên phải (`456pt`). Hiện đủ SF Symbol, `nuanceTag`, `meaning`, `trapNote` (khung cảnh báo màu `amber`), câu 2 vế (che Vế 2 mặc định, chạm để mở), nút loa TTS, nút `Mastered`, và chip nhảy chéo `→ <target.phrase>`.
3. **Tab 2 — Studio (`Blueprint 5 + Blueprint 4`):**
   - `FrostedHeaderBar` + `SegmentedPillControl` (`2-Stop` | `3-Stop`) có sliding indicator (`matchedGeometryEffect`, tắt khi reduced motion).
   - Dải lọc ngang gọn cho `Start Verb` và `LogicType`.
   - Focus Stage căn giữa (`maxWidth: 680pt`): Pipeline node cards nối bởi chip `LogicType`, khung câu Active Recall với các ô trống chạm mở trực tiếp, nút Toggle nghĩa tiếng Việt, thanh điều khiển tốc độ TTS (`0.8x / 1.0x / 1.15x`) và nút CTA `Shuffle`.
4. **Tab 3 — Quiz (`Blueprint 5`):**
   - Header gọn + `FlatProgressBar` (`6pt`, Capsule) + bộ đếm `n / 12` (`monospacedDigit`) + streak badge (`orange`).
   - Thẻ câu hỏi tập trung hiển thị câu có chỗ trống `________`, nhãn loại câu (`Cross-Verb` / `Nuance Trap`), 4 nút lựa chọn dạng nguyên thể (`phrase`) vùng chạm `>= 44pt`, phản hồi tức thì đúng/sai (`emerald` / `rose`) + giải thích `trapNote` + nút nghe TTS câu đầy đủ.
   - Màn tổng kết: `CircularScoreGauge` tô màu theo **Score Threshold Palette** (`>=80` emerald, `65–79` blue, `45–64` amber, `<45` rose) + danh sách câu sai kèm nút làm lượt mới.
5. **Settings & Data Modal (`SheetModal + In-Modal Sub-View`):**
   - Không xếp chồng modal: đi từ `Settings` → `Data & Backup` bằng In-Modal Sub-View (`< Back` + `flip-reveal`).
   - `Reset Progress` và `Remove Imported Pack` bắt buộc dùng **Inline Confirmation** (khung `rose.softBg` + nút `Cancel` / `Confirm`), **tuyệt đối không dùng system alert**.
   - Microcopy siêu ngắn (1–2 từ), đủ 5 trạng thái (`Loading`, `Empty` viền đứt + CTA xóa bộ lọc, `Error` + Retry, `Success Toast`, `Undo`), 100% Light + Dark parity và `accessibilityReduceMotion`.

---

## 7. Bước Tiếp Theo Sau Khi Chốt Spec

1. **Sinh bộ dữ liệu chuẩn hóa `seed_data.json`** (163 `PhraseItem`, 16–20 `SpectrumLane` phủ 100%, `>= 24` `StoryChain` 3 trạm) kèm script Python kiểm định tự động đối chiếu với [schema.json](file:///Users/dotuyen/workspace/mine/kkkkk-english/guide/schema.json) và đủ 8 luật `DataValidator`.
2. **Khởi tạo Xcode Project `Speaking`** theo cấu trúc thư mục trong [app.md](file:///Users/dotuyen/workspace/mine/kkkkk-english/guide/app.md#L189-L214) và triển khai lần lượt 5 chặng (Models + Seed Loader → TTS + Persistence → SpectrumStore → Studio & Quiz Engines → SwiftUI Views chuẩn `ui_ux.md`).
