# Academic Speaking & Q&A — Đặc Tả Module (Spec v1.0)

> Tài liệu đặc tả kiến trúc dữ liệu, quy tắc kiểm định và giao diện cho tab **`Academic`** trong ứng dụng **Speaking** (SwiftUI iOS / macOS), chuyển hóa toàn bộ nội dung [academic.md](academic.md) thành công cụ luyện **Thuyết trình (Presentation)**, **Phản biện (Q&A / Defense)** và **Lắp ghép Chunk học thuật**.

---

## 1. Mục tiêu sản phẩm

Khác với 4 tab động từ lõi (`Spectrum`, `Nuance Axes`, `Studio`, `Quiz`), tab **`Academic`** tập trung vào **phản xạ nói học thuật theo tình huống**:
- **Playbook (Sổ tay Tình huống):** 12 công thức Intent chia rõ 2 mạch **Presentation Flow (7)** và **Q&A & Defense (5)**, hỗ trợ **Active Recall** (che/lật từng khúc Opener / Core / Closer), **Tap-to-Swap** (đổi biến thể chunk ngay trên câu mẫu) và nghe ngữ điệu bằng **TTS**.
- **Live Drill (Phòng tập Phản xạ):**
  - **Q&A Simulator:** Câu hỏi phản biện thực tế của reviewer/khán giả (có đọc TTS) + bộ đếm nhịp 5s/8s + 2 mức độ (`Guided` hiện khung 3 thẻ / `Real Q&A` ẩn gợi ý) + tự chấm `Smooth` / `Again`.
  - **Slide Flow Sprint:** Chuỗi 3 bước thuyết trình liên tiếp (3 slide liền mạch) kèm câu nói mẫu nối mạch để luyện chuyển slide mượt.
- **Chunks (Kho Mảnh Ghép & Composer):** 68 chunks chia thành 3 tầng cố định (`Opener` · `Core` · `Closer`) theo chuẩn **Mẫu 4 (Multi-Column Composer / Builder)** trong [ui_ux.md](ui_ux.md) — hỗ trợ điền biến `[X]`/`[Y]` theo preset chuyên ngành hoặc gõ tay, nghe TTS, Copy, và **Pin** thành Talk Cheat Sheet.

---

## 2. Quy ước màu sắc ngữ nghĩa (3-Slot Palette)

Dùng lại `DomainPalette` tập trung trong `AppTheme.swift`:
- **Opener (Mở khung & Chuyển ý):** `.blue`
- **Core (Động từ & Lõi lập luận):** `.violet`
- **Closer (Điều kiện, Phạm vi & Rào đón):** `.teal`

---

## 3. Mô hình dữ liệu (`academic` trong `seed_data.json`)

Trường `academic` là một khóa top-level tùy chọn trong `ContentPackDocument` (`schema.json`) để đảm bảo tương thích ngược 100% với các gói dữ liệu cũ và hỗ trợ import mở rộng trong tương lai.

| Thực thể | Vai trò |
|---|---|
| `AcademicChunkGroup` | 19 nhóm ý định (7 Opener, 6 Core, 6 Closer), có `id`, `slot`, `title`, `subtitleVi`, `icon`. |
| `AcademicChunk` | 68 mảnh ghép ngôn ngữ, gắn `groupId`, `slot`, `template`, `spokenForm`, `grammarTag`, `meaningVi`, `nuanceNote`. |
| `AcademicFormula` | 12 tình huống thuyết trình / Q&A (`context`: `presentation \| qa`), `triggerVi`, `formulaTags`, `recommendedGroupIds`, danh sách `examples` có exact 3-slot spans (`openerSpan`, `coreSpan`, `closerSpan`). |
| `AcademicQAPrompt` | 12 câu hỏi phản biện thực tế gắn `formulaId`, `questionEn`, `questionVi`, `modelAnswerEn`, `modelAnswerVi`, `openerSpan`, `coreSpan`, `closerSpan`, `tipVi`. |
| `AcademicFlowSprint` | 6 chuỗi thuyết trình 3 bước liên tiếp (`steps`: 3 bước gồm `stageLabel`, `formulaId`, `lineEn`, `lineVi`, `openerSpan`, `coreSpan`, `closerSpan`). |
| `AcademicDomainPreset` | Các bộ biến mẫu `[X]`, `[Y]`, `[Z]` theo lĩnh vực (*AI / ML*, *Systems*, *General Research*) dùng trong Composer. |

---

## 4. Quy tắc kiểm định (`DataValidator` & `validate_seed.py`)

Khi `academic` có mặt trong `ContentPackDocument`, mọi quy tắc sau đều được kiểm tra tự động:
1. **Unique kebab-case IDs** cho `groups`, `chunks`, `formulas`, `qaPrompts`, `flowSprints`, `domainPresets`.
2. **Slot Integrity:** Mỗi `AcademicChunk` phải trỏ tới `groupId` tồn tại và có `chunk.slot == group.slot`.
3. **Formula & Example Span Safety:**
   - `openerId`, `coreId`, `closerId` phải tồn tại và khớp đúng slot (`opener`, `core`, `closer`).
   - `openerSpan`, `coreSpan`, `closerSpan` phải xuất hiện **chính xác 1 lần** trong `fullEn` và **không chồng lấn** (đảm bảo highlight 3 màu & Active Recall luôn chính xác).
4. **Q&A Prompt Span Safety:** `formulaId` phải tồn tại; 3 span (`openerSpan`, `coreSpan`, `closerSpan`) xuất hiện chính xác 1 lần và không chồng lấn trong `modelAnswerEn`.
5. **Flow Sprint Integrity:** Mỗi sprint có đúng 3 bước, mọi `formulaId` tồn tại, 3 span mỗi bước khớp chính xác 1 lần và không chồng lấn trong `lineEn`.

---

## 5. Lưu trữ tiến độ người dùng (`PersistenceModels`)

Bổ sung các trường tùy chọn (backward-compatible) trong `PersistedUserState` và `UserBackupDocument`:
- `academicMasteredIds: [String]?` — danh sách `formula.id` / `chunk.id` đã thuộc.
- `academicNeedsPracticeIds: [String]?` — danh sách `qaPrompt.id` đánh dấu `Again` để ưu tiên hiện lại trong `Live Drill`.
- `pinnedAcademicCombos: [PinnedAcademicCombo]?` — các câu người dùng ghim trong `Composer` / `Playbook` làm Talk Cheat Sheet (lưu kèm `note`, `fullEn`, `openerId`, `coreId`, `closerId`, `createdAt`).
