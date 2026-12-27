# Speaking — Hướng Dẫn Xây Dựng Ứng Dụng iOS Native (Swift / SwiftUI)

Tài liệu này tập trung hoàn toàn vào **ý tưởng lõi, kiến trúc dữ liệu, thuật toán xử lý và cách triển khai Native iOS** cho ứng dụng ôn chéo 6 động từ lõi (`GET · TAKE · MAKE · HAVE · GO · COME`).

---

## 1. Ý Tưởng Cốt Lõi Của Hệ Thống

Thay vì vẽ sơ đồ tư duy tỏa tròn (Mindmap 1 chiều dễ rối khi có nhiều liên kết ngang), Speaking tách bài toán học cụm từ thành **2 tầng độc lập nhưng liên thông**:

1. **Tầng Tĩnh — Cấu trúc hóa Sắc thái (Spectrum Lanes):**
   - Gom các cụm từ theo **bản chất ngữ nghĩa** thay vì chỉ gom theo động từ.
   - Chia thành 3 hình thái logic:
     - `scale` (Thang đo tăng tiến): từ nhẹ đến nặng / từ bắt đầu đến hoàn tất.
     - `contrast` (Đối lập ý chí): cột thụ động/sẵn có `≠` cột chủ động/tạo mới.
     - `perspective` (Đổi vai & chiều không gian): cặp đối ứng `⇄` (khách – chủ, đi – về).
2. **Tầng Động — Đồ thị Ôn chéo & Phản xạ (Cross-Verb Flow):**
   - Mỗi cụm từ (`PhraseItem`) luôn gắn với **ít nhất 1 cụm đích (`targetId`) thuộc một động từ lõi khác**, nối với nhau bằng 1 quan hệ logic (`Cause → Effect`, `Problem → Solution`, `Contrast → Shift`...).
   - Dữ liệu liên kết được **ẩn mặc định** và chỉ kích hoạt khi người dùng chọn 1 cụm (Spotlight) hoặc bấm **Shuffle** để tạo chuỗi 2–3 trạm (Story Pipeline).
   - Áp dụng **Active Recall**: mặc định che Vế 2 / Vế 3 để người học tự bật phản xạ miệng trước khi lật đáp án và nghe TTS.

---

## 2. Tech Stack Native iOS Đề Xuất

Giữ stack tối giản, thuần hệ sinh thái Apple để dễ bảo trì và chạy mượt 100% offline:

- **Ngôn ngữ & Framework:** Swift/ SwiftUI mới.
- **Kiến trúc:** MVVM + Service Layer (tách biệt hoàn toàn `Data`, `Logic Engine`, `Audio`, và `View`).
- **Lưu trữ Offline (Persistence):**
  - Dữ liệu từ vựng gốc: nhúng file `seed_data.json` trong App Bundle (dễ cập nhật hoặc import thêm file JSON mới từ các bài học khác).
  - Dữ liệu người dùng (trạng thái `mastered`, lịch sử câu sai, dữ liệu import thêm): **SwiftData** (hoặc `JSON` lưu trong `FileManager.documentsDirectory` nếu muốn cực gọn nhẹ).
- **Âm thanh (Text-to-Speech):** `AVFoundation` (`AVSpeechSynthesizer` + `AVAudioSession`).
- **Import / Export JSON:** `UniformTypeIdentifiers` + `.fileImporter` / `ShareLink` (native iOS Files & Share Sheet).

---

## 3. Thiết Kế Mô Hình Dữ Liệu (Data Model)

Tất cả các module (Spectrum Board, Flow Studio, Quiz) dùng chung **1 nguồn dữ liệu duy nhất (Single Source of Truth)**.

```swift
import Foundation

// 1. Các Enum cốt lõi
enum CoreVerb: String, Codable, CaseIterable, Identifiable {
    case get = "GET"
    case take = "TAKE"
    case make = "MAKE"
    case have = "HAVE"
    case go = "GO"
    case come = "COME"
    var id: String { rawValue }
}

enum LaneShape: String, Codable {
    case scale        // Thang đo tăng tiến
    case contrast     // 2 cột đối lập
    case perspective  // Cặp đổi vai / chiều
}

enum LogicType: String, Codable, CaseIterable {
    case causeEffect = "cause-effect"
    case problemSolution = "problem-solution"
    case causeResult = "cause-result"
    case contrastShift = "contrast-shift"
    case conditionOutcome = "condition-outcome"
}

// 2. Ví dụ ôn chéo 2 vế (bắt buộc targetId khác động từ với cụm chính)
struct CrossExample: Codable, Hashable {
    let logicType: LogicType
    let targetId: String          // ID cụm ôn chéo ở động từ khác
    let clause1En: String         // Chuỗi con nguyên văn của cụm chính trong câu
    let clause2En: String         // Chuỗi con nguyên văn của cụm đích trong câu
    let fullSentenceEn: String
    let fullSentenceVi: String
}

// 3. Thực thể cụm từ (Node trong đồ thị)
struct PhraseItem: Codable, Identifiable, Hashable {
    let id: String                // kebab-case, duy nhất toàn app
    let verb: CoreVerb
    let phrase: String
    let icon: String
    let nuanceTag: String
    let meaning: String
    let trapNote: String
    let vIngTrap: Bool
    let example: CrossExample
}

// 4. Làn sắc thái (Nhóm chứa danh sách ID)
struct PerspectivePair: Codable, Hashable {
    let a: String                 // PhraseItem.id
    let b: String                 // PhraseItem.id
    let label: String
}

struct SpectrumLane: Codable, Identifiable {
    let id: Int
    let shape: LaneShape
    let title: String
    let subtitle: String
    // Dùng tùy theo shape:
    let items: [String]?                 // cho .scale
    let uturnId: String?                 // điểm quay xe trong .scale (nếu có)
    let leftTitle: String?               // cho .contrast
    let rightTitle: String?              // cho .contrast
    let leftIds: [String]?               // cho .contrast
    let rightIds: [String]?              // cho .contrast
    let pairs: [PerspectivePair]?        // cho .perspective
}

// 5. Chuỗi chuyện 3 trạm (3 động từ khác nhau)
struct StoryChain: Codable, Identifiable {
    let id: String
    let title: String
    let nodeIds: [String]         // 3 ID thuộc 3 CoreVerb khác nhau
    let links: [LogicType]        // 2 quan hệ logic nối giữa 3 trạm
    let spans: [String]           // 3 chuỗi con nguyên văn để tô màu / che
    let fullEn: String
    let fullVi: String
}
```

### Quy tắc toàn vẹn dữ liệu (Data Integrity)
Khi load `seed_data.json` hoặc khi người dùng Import JSON mới, chạy hàm `validate()` để kiểm tra:
- Mọi `targetId`, `items`, `leftIds`, `rightIds`, `nodeIds` đều tồn tại trong `phraseMap: [String: PhraseItem]`.
- `clause1En` và `clause2En` (hoặc `spans`) phải là **substring khớp chính xác** trong `fullSentenceEn` để engine highlight và che chỗ trống không bị lỗi.

---

## 4. Ba Động Cơ Xử Lý Cốt Lõi (Core Engines)

### Engine 1: Spectrum & Spotlight Graph Engine (`SpectrumStore`)
Quản lý trạng thái lọc và đồ thị tiêu điểm trên màn hình tổng quan:
- **Tra cứu O(1):** Lưu `phraseMap: [String: PhraseItem]` song song với mảng `phrases` để truy xuất cụm đích tức thì.
- **Trạng thái hiển thị của từng thẻ (CardState):**
  ```swift
  enum CardHighlightState {
      case normal
      case selected       // Đang được chọn làm tâm điểm
      case linkedTarget   // Là targetId của thẻ đang chọn
      case dimmed         // Không liên quan hoặc không khớp bộ lọc
  }
  ```
- **Thuật toán nhảy chéo (`jumpToPartner`):** Khi người dùng bấm vào cụm đích trên thanh Story Flow, cập nhật `selectedId = current.example.targetId`, reset trạng thái che Vế 2 (`isClause2Revealed = false`), và phát tín hiệu `scrollToId` để cuộn tới đúng thẻ đích.

### Engine 2: Cross-Verb Shuffle & Active Recall Engine (`StudioEngine`)
Xử lý chế độ luyện mạch câu 2 trạm và 3 trạm:
- **Chế độ 3 trạm:** Lọc danh sách `StoryChain` theo `startVerb` (động từ của `nodeIds[0]`) và `logicFilter` (`links.contains(logicFilter)`).
- **Chế độ 2 trạm:** Lấy trực tiếp từ `phrases` đã lọc theo `verb` và `example.logicType`, ghép thành cặp `[phrase, phraseMap[phrase.example.targetId]!]`.
- **Thuật toán Highlight & Che chỗ trống bằng `AttributedString`:**
  - Duyệt qua mảng `spans` trong `fullSentenceEn`.
  - Nếu `index >= 1` và `isHideMode == true` và `!revealedIndices.contains(index)`: thay thế substring đó bằng token `[ ??? · VERB ]` (có thể gắn custom link để chạm vào là mở `revealedIndices.insert(index)`).
  - Ngược lại: tô màu nền/chữ theo `CoreVerb` tương ứng.
- **Cơ chế Shuffle:** Chọn ngẫu nhiên chỉ số mới khác chỉ số hiện tại, xóa sạch `revealedIndices`, chạy timer ngắn (300–400ms) đổi nhanh 3–4 giá trị giả trước khi khóa kết quả cuối để tạo cảm giác phản xạ.

### Engine 3: Reflex Quiz Generator (`QuizEngine`)
Tự động sinh 12 câu hỏi mới mỗi lượt, không cần viết cứng ngân hàng câu hỏi riêng:
1. **6 câu Ghép Vế 2 (Cross-Verb Completion):**
   - Chọn ngẫu nhiên 6 `PhraseItem` làm nguồn.
   - Đáp án đúng là `target = phraseMap[p.example.targetId]`.
   - Ẩn `p.example.clause2En` trong `p.example.fullSentenceEn` thành `________`.
   - Chọn 3 đáp án nhiễu ngẫu nhiên từ `phrases` (khác `target.id` và `p.id`).
2. **6 câu Phá Bẫy Sắc Thái & Ngữ Pháp (`+V-ing`):**
   - Chọn 6 cụm từ danh sách `trapIds` (hoặc các cụm có `vIngTrap == true` / thuộc làn `contrast`, `perspective`).
   - Ẩn `p.example.clause1En` thành `________`.
   - Ưu tiên lấy đáp án nhiễu từ **cùng làn sắc thái** (ví dụ `have time` vs `make time`, `come over` vs `have [sb] over`) để ép não phân biệt đúng bản chất.
3. **Chấm điểm & Ôn lại câu sai:** Lưu `streak`, `score`, và mảng `missedQuestions` để hiển thị tóm tắt cuối lượt.

---

## 5. Âm Thanh Native (TTS) & Lưu Trữ Dữ Liệu

### 1. Native Text-to-Speech (`TTSService`)
So với Web Speech API, `AVSpeechSynthesizer` trên iOS ổn định hơn rất nhiều và không bị lỗi treo hàng đợi:
- Cấu hình `AVAudioSession` với category `.playback` để **vẫn phát tiếng ngay cả khi gạt nút im lặng vật lý** bên hông iPhone.
- Trước khi đọc câu mới, luôn gọi `synthesizer.stopSpeaking(at: .immediate)` để tránh xếp hàng chồng tiếng.
- Chọn giọng `AVSpeechSynthesisVoice(language: "en-US")` (ưu tiên giọng `enhanced` / `premium` nếu máy đã tải).
- Quy đổi tốc độ đọc:
  - `0.8x` → `AVSpeechUtteranceDefaultSpeechRate * 0.8`
  - `1.0x` → `AVSpeechUtteranceDefaultSpeechRate`
  - `1.15x` → `AVSpeechUtteranceDefaultSpeechRate * 1.15`

### 2. Lưu Tiến Độ & Import/Export JSON (`PersistenceService`)
- **Trạng thái đã thuộc (`masteredIds: Set<String>`):** Lưu trực tiếp vào `UserDefaults` hoặc bảng `MasteryRecord` trong SwiftData mỗi khi người dùng đánh dấu.
- **Import JSON mở rộng:** Khi bạn học thêm động từ mới (như `PUT`, `KEEP`, `GIVE`...) và xuất JSON theo schema chuẩn, dùng `.fileImporter(allowedContentTypes: [.json])` để giải mã, chạy `validate()`, rồi gộp (`merge`) vào kho dữ liệu local mà không ghi đè tiến độ cũ.
- **Export Backup:** Encode toàn bộ `masteredIds` + các bộ từ đã import thành JSON và chia sẻ qua `ShareLink`.

---

## 6. Cấu Trúc Thư Mục Project Xcode

```text
Speaking/
├── App/
│   └── SpeakingApp.swift          # Điểm khởi chạy, inject Stores
├── Resources/
│   └── seed_data.json                 # Kho 65 cụm + 12 làn + 16 chuỗi 3 trạm
├── Models/
│   ├── CoreModels.swift               # CoreVerb, LaneShape, LogicType, PhraseItem
│   ├── LaneAndChainModels.swift       # SpectrumLane, StoryChain
│   └── QuizModels.swift               # QuizQuestion, QuizResult
├── Services/
│   ├── DataLoaderService.swift        # Load seed_data.json, Validate, Import/Export
│   ├── PersistenceService.swift       # Lưu masteredIds & user settings
│   └── TTSService.swift               # AVSpeechSynthesizer wrapper
├── Engines/
│   ├── SpectrumStore.swift            # Logic lọc, Spotlight, nhảy chéo
│   ├── StudioEngine.swift             # Logic Shuffle 2/3 trạm, Active Recall
│   └── QuizEngine.swift               # Sinh 12 câu hỏi động, chấm điểm
└── Views/
    ├── Spectrum/                      # View hiển thị 3 hình thái Làn + Ribbon
    ├── Studio/                        # View Pipeline 2/3 trạm + Nút Shuffle
    └── Quiz/                          # View Trắc nghiệm 12 câu + Tổng kết
```

---

## 7. Lộ Trình Triển Khai Từng Bước (5 Chặng)

1. **Bước 1 — Dựng lõi Dữ liệu & Seed:** Tạo toàn bộ struct `Codable` trong `Models/`, xuất dữ liệu hiện tại ra file `seed_data.json` bỏ vào Xcode Bundle, viết `DataLoaderService` kèm hàm kiểm tra `validate()` đảm bảo 100% `targetId` và `spans` khớp nhau.
2. **Bước 2 — Xây `TTSService` & `PersistenceService`:** Test đọc tiếng Anh với `AVSpeechSynthesizer` ở 3 tốc độ và test lưu/đọc `masteredIds` khi tắt mở lại app.
3. **Bước 3 — Code `SpectrumStore`:** Hoàn thiện logic lọc đa chiều (`verb`, `shape`, `vIngTrap`, `search`), tính `CardHighlightState` và hàm `jumpToPartner`.
4. **Bước 4 — Code `StudioEngine` & `QuizEngine`:** Viết hàm xử lý `AttributedString` để tô màu và che Vế 2/Vế 3; viết thuật toán sinh 12 câu hỏi tự động cho Quiz.
5. **Bước 5 — Nối View & Chạy thử trên iPhone thật:** Ghép 3 màn hình vào `TabView`, cắm cáp chạy qua Xcode lên iPhone để test thực tế âm thanh TTS (khi gạt nút im lặng) và độ mượt của thao tác Shuffle / Active Recall.