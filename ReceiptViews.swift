import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers
import VisionKit

// MARK: - Huy hiệu phân loại: 4 tín hiệu cùng lúc (màu + icon + chữ + badge đuôi thẻ)

struct ClassificationBadge: View {
    var kind: Classification
    var cardLast4: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: kind.iconName)
            Text(kind.label)
            if let cardLast4, !cardLast4.isEmpty {
                Text("•• \(cardLast4)")
            }
        }
        .font(.caption.bold())
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(kind.color)
        .background(kind.color.opacity(0.15))
        .clipShape(Capsule())
    }
}

// MARK: - Cửa chẩn đoán F3 (WP1): xem văn bản đọc thô — bằng chứng gốc khi đọc sai
//
// Một component dùng chung cho cả 2 màn (Kiểm Lại + Chi Tiết) để hành vi
// không lệch nhau: DisclosureGroup mặc định THU GỌN (không truyền
// isExpanded), chữ monospaced cỡ caption, chọn/copy được để anh gửi
// nguyên văn khi báo lỗi. `title` là tham số để WP3 (đường PDF) chỉ cần
// truyền nhãn "Văn bản trong PDF" ở 2 điểm gọi — không dựng lại viewer.
// WP1 chỉ có đường OCR nên cả 2 điểm gọi đều dùng nhãn OCR (mặc định).

/// WP3 bước 2 — QUYẾT NHÃN F3 (chốt ở cổng WP3): nhãn phải nói đúng
/// ĐƯỜNG nào sinh ra chữ (CODE-AUDIT F3 mục 3), không chỉ nguồn nạp:
/// lớp chữ PDF -> "Văn bản trong PDF"; PDF render->OCR -> "Văn bản OCR
/// gốc (từ PDF)"; mọi đường ảnh -> "Văn bản OCR gốc". Một helper dùng
/// chung cho Kiểm Lại (theo draft) và Chi Tiết (theo bản ghi đã lưu).
func rawTextTitle(sourceType: SourceType, isPDFTextLayer: Bool) -> String {
    if isPDFTextLayer { return "Văn bản trong PDF" }
    if sourceType == .pdfImport { return "Văn bản OCR gốc (từ PDF)" }
    return "Văn bản OCR gốc"
}

struct RawTextDisclosure: View {
    var text: String
    var title: String = "Văn bản OCR gốc"

    var body: some View {
        DisclosureGroup(title) {
            Text(text)
                .font(.caption.monospaced())
                .textSelection(.enabled)
        }
    }
}

// MARK: - WP2 bước 2: dấu phiên bản bộ đọc (ACCOUNTING-SPEC F4, mức tối thiểu)
//
// Mọi hoá đơn lưu qua ReviewView.save() đều đóng dấu này vào
// Receipt.parserVersion, để sau này biết bản ghi nào do bộ đọc nào sinh ra
// khi đối chiếu lỗi đọc. Giá trị hiện tại = bộ đọc Build 1 (ReceiptParser
// chưa đổi ở WP2); WP4 (thi đấu engine) thắng/thua xong thì cập nhật
// hằng này cùng lúc thay engine — không sửa ngược bản ghi cũ.
//
// REPARSE (2026-11-10): hằng này THỰC SỰ được nâng lần đầu — các engine
// WP4/WP5/M1-FIX đã thay nhau trên main mà dấu vẫn nằm ở "build1-parser"
// (nợ ghi nhận ở cổng WP5), nên MỌI bản ghi hiện có (kể cả bản ghi do
// bản M1 lưu) đều mang dấu cũ hoặc rỗng. Giá trị mới "m1fix-reparse-1"
// là mã duy nhất của thế hệ bộ đọc WP5 + M1-FIX + điểm vào reparse;
// nút "Đọc lại" ở màn Chi Tiết dùng phép so parserVersion != hằng này
// (cộng điều kiện status == needsReview) để nhận diện tờ "cũ". Đọc lại
// một tờ đã mang dấu hiện hành cho kết quả số y hệt (cùng bộ đọc) —
// phép so chỉ quyết định nút có hiện hay không, không đổi số.

// IMGFIX (2026-11-10): từ bản này, hằng này là DẤU BẢN BUILD trong app —
// mỗi bản giao cho anh mang một mã duy nhất, in ngay trong màn Chi Tiết
// (dòng "Bản bộ đọc của app") để ảnh chụp tự khai đang chạy bản nào.
// IMGFIX = "m1fix-reparse-3".
//
// SCANPRO (2026-11-10): cộng nút chụp lại bản gốc bằng máy quét tài
// liệu (VNDocumentCamera) ngay trong màn Chi Tiết — mã mới
// "m1fix-reparse-4".
//
// INTEGRATE-V2 (2026-11-11): đưa kết quả chấm lại buổi đo vào app
// chính — mặt trước quay về đọc đơn kiểu A0/OCRFIX, Parser cộng
// nhánh trích món cùng-dòng + vá tầng totals/ngày (xem Parser.swift).
// Mã mới "core-v2-1". Gói này KHÔNG đổi gì ở file này ngoài dấu bản:
// nút Đọc lại, mục Ảnh gốc và nút Chụp lại bản gốc giữ nguyên.

let currentParserVersion = "core-v2-1"

// MARK: - WP5 bước 3: nhãn nguồn tên tiệm (WP5-SPEC mục 3/4)
//
// ParseResult.vendorSource là mã máy của identifyVendor ("tier1-exact" |
// "tier1-fuzzy" | "tier2-anchor"); màn Kiểm Lại dịch ra chữ cho anh biết
// tên tiệm đến từ bằng chứng nào. Giá trị lạ/không có -> nil (không hiện
// nhãn bịa). Chỉ hiển thị — không nơi nào ghi nhãn này xuống model (model
// WP2 không có trường nguồn tiệm; độ tin cậy đã nằm ở vendorConfidence
// và kỷ luật Hộp Chờ đi qua warnings như cũ).

func vendorSourceText(_ source: String?) -> String? {
    switch source {
    case "tier1-exact":
        return "Nguồn tên tiệm: khớp tên in trên hoá đơn."
    case "tier1-fuzzy":
        return "Nguồn tên tiệm: khớp mờ tên in trên hoá đơn — anh kiểm tra giúp."
    case "tier2-anchor":
        return "Nguồn tên tiệm: nhận qua địa chỉ/số điện thoại — anh kiểm tra giúp."
    default:
        return nil
    }
}

// MARK: - Cờ kiểm tra lại trên 1 hoá đơn đã lưu (chỉ hiển thị, không sửa số)

/// IMGFIX: tờ còn file ảnh gốc nào tải được trong kho bằng chứng không.
/// Bằng chứng gộp cả imageFileName (Build 1) lẫn originalImageFileNames
/// (WP2/WP3 — vd file PDF nguyên byte) qua allOriginalImageFileNames:
/// chỉ cần MỘT file còn tải được là bằng chứng còn. ImageStore.load với
/// tên .pdf tự render trang 1 nên PDF gốc cũng tính là còn bằng chứng.
/// TỐI ƯU (v0.2): chỉ kiểm file CÒN TRÊN MÁY, không giải mã ảnh / render
/// PDF như trước (trước đây mỗi lần vẽ màn Chi Tiết là mở hết mọi ảnh gốc).
func receiptHasOriginalImage(_ receipt: Receipt) -> Bool {
    receipt.allOriginalImageFileNames.contains { ImageStore.fileExists($0) }
}

func receiptFlags(_ receipt: Receipt) -> [String] {
    var flags: [String] = []
    if let subtotal = receipt.subtotalCents, !receipt.items.isEmpty {
        let sum = receipt.items.reduce(0) { $0 + ($1.amountCents ?? 0) }
        if abs(sum - subtotal) > 2 {
            flags.append("Tổng các món (\(formatMoney(cents: sum))) khác subtotal (\(formatMoney(cents: subtotal)))")
        }
    }
    if let subtotal = receipt.subtotalCents, let total = receipt.totalCents {
        let tax = receipt.taxCents ?? 0
        if abs(subtotal + tax - total) > 2 {
            flags.append("Subtotal + thuế khác tổng tiền")
        }
    }
    if receipt.totalCents == nil {
        flags.append("Thiếu tổng tiền")
    }
    if receipt.classification == .business && receipt.businessPurpose.trimmingCharacters(in: .whitespaces).isEmpty {
        flags.append("Thiếu mục đích business — sở thuế hay soi điểm này")
    }
    if receipt.classification == .unknown {
        flags.append("Chưa phân loại Cá nhân / Business")
    }
    // IMGFIX: ảnh gốc là bằng chứng BẮT BUỘC (trình accountant) — tờ
    // không còn file gốc nào tải được phải kêu thành cờ trong khu
    // "Cần kiểm lại", không được im lặng như trước (bài học tờ Home
    // Depot 2026-11-10: số đã đúng hết mà ảnh gốc mất không ai hay).
    if !receiptHasOriginalImage(receipt) {
        flags.append("Thiếu ảnh gốc — cần gắn lại để đủ bằng chứng")
    }
    return flags
}

// MARK: - Dòng hoá đơn trong danh sách

struct ReceiptRowView: View {
    var receipt: Receipt

    var body: some View {
        HStack(spacing: 12) {
            // v0.2: ảnh nhỏ giải mã nền + cache (trước: đọc nguyên ảnh gốc
            // vài MB ngay trong lúc vẽ mỗi dòng).
            ReceiptThumbnailView(fileName: receipt.imageFileName)
            VStack(alignment: .leading, spacing: 3) {
                Text(receipt.vendor.isEmpty ? "(Chưa rõ tiệm)" : receipt.vendor)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(receipt.date, format: .dateTime.day().month().year())
                    if !receipt.category.isEmpty {
                        Text("· \(receipt.category)")
                            .lineLimit(1)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ClassificationBadge(kind: receipt.classification, cardLast4: receipt.cardLast4)
                    if receipt.status == .needsReview {
                        Text("Chờ duyệt")
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                    }
                }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                Text(formatMoney(optionalCents: receipt.totalCents))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .strikethrough(receipt.excludedFromTotals)
                    .foregroundStyle(receipt.excludedFromTotals ? Color.secondary : Color.primary)
                if receipt.excludedFromTotals {
                    Text("không tính")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Danh sách hoá đơn (gom theo tháng, có tổng chạy theo bộ lọc)

enum ReceiptSortOrder: String, CaseIterable, Identifiable {
    case newest, oldest, amountHigh, amountLow, vendor
    var id: String { rawValue }
    var label: String {
        switch self {
        case .newest: return "Mới nhất trước"
        case .oldest: return "Cũ nhất trước"
        case .amountHigh: return "Tiền nhiều nhất"
        case .amountLow: return "Tiền ít nhất"
        case .vendor: return "Theo tên tiệm"
        }
    }
    /// Sắp theo ngày thì gom theo tháng; sắp kiểu khác thì hiện 1 danh sách phẳng.
    var groupsByMonth: Bool { self == .newest || self == .oldest }
}

enum ReceiptStatusFilter: String, CaseIterable, Identifiable {
    case all, needsReview, reviewed, missingImage, excluded
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "Mọi trạng thái"
        case .needsReview: return "Chờ duyệt"
        case .reviewed: return "Đã duyệt"
        case .missingImage: return "Thiếu ảnh gốc"
        case .excluded: return "Không tính vào tổng"
        }
    }
}

/// Tìm không phân biệt hoa/thường VÀ không phân biệt dấu:
/// gõ "hoa don" vẫn ra "hoá đơn", gõ "sams" ra "SAM'S".
func textMatches(_ haystack: String, _ needle: String) -> Bool {
    guard !needle.isEmpty else { return true }
    return haystack.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
}

struct ReceiptListView: View {
    var onlyNeedsReview: Bool = false
    /// v0.2: false khi được đẩy vào từ một NavigationStack khác (Trang
    /// Chủ) — tránh NavigationStack lồng nhau (cờ rủi ro #5 của Build 1).
    var embedInNavigation: Bool = true

    @Query(sort: \Receipt.date, order: .reverse) private var receipts: [Receipt]
    @Environment(\.modelContext) private var modelContext
    @State private var searchText = ""
    @State private var kindFilter: Classification? = nil
    @State private var statusFilter: ReceiptStatusFilter = .all
    @State private var yearFilter: Int? = nil
    @State private var sortOrder: ReceiptSortOrder = .newest
    @State private var pendingDelete: Receipt? = nil
    @State private var exportItem: ExportItem? = nil
    @State private var exportError: String? = nil

    private var availableYears: [Int] {
        Array(Set(receipts.map(\.taxYear))).sorted(by: >)
    }

    private var hasActiveFilter: Bool {
        kindFilter != nil || statusFilter != .all || yearFilter != nil
    }

    private func computeFiltered() -> [Receipt] {
        let needle = searchText.trimmingCharacters(in: .whitespaces)
        // Gõ số tiền ("216.80", "$216.8") -> tìm cả theo tổng tiền.
        let needleCents: Int? = needle.rangeOfCharacter(from: .decimalDigits) != nil ? dollarsTextToCents(needle) : nil
        let list = receipts.filter { receipt in
            if onlyNeedsReview && receipt.status != .needsReview { return false }
            if let kindFilter, receipt.classification != kindFilter { return false }
            if let yearFilter, receipt.taxYear != yearFilter { return false }
            switch statusFilter {
            case .all: break
            case .needsReview: if receipt.status != .needsReview { return false }
            case .reviewed: if receipt.status != .reviewed { return false }
            case .missingImage: if receiptHasOriginalImage(receipt) { return false }
            case .excluded: if !receipt.excludedFromTotals { return false }
            }
            if !needle.isEmpty {
                if let needleCents, receipt.totalCents == needleCents { return true }
                if textMatches(receipt.vendor, needle) { return true }
                if textMatches(receipt.category, needle) { return true }
                if textMatches(receipt.note, needle) { return true }
                if textMatches(receipt.businessPurpose, needle) { return true }
                if let last4 = receipt.cardLast4, last4 == needle { return true }
                if receipt.items.contains(where: { textMatches($0.name, needle) }) { return true }
                return textMatches(receipt.ocrRawText, needle)
            }
            return true
        }
        switch sortOrder {
        case .newest: return list
        case .oldest: return list.reversed()
        case .amountHigh: return list.sorted { ($0.totalCents ?? Int.min) > ($1.totalCents ?? Int.min) }
        case .amountLow: return list.sorted { ($0.totalCents ?? Int.max) < ($1.totalCents ?? Int.max) }
        case .vendor: return list.sorted { $0.vendor.localizedCaseInsensitiveCompare($1.vendor) == .orderedAscending }
        }
    }

    private func monthGroups(_ filtered: [Receipt]) -> [(key: String, title: String, items: [Receipt])] {
        let calendar = Calendar.current
        var order: [String] = []
        var buckets: [String: (title: String, items: [Receipt])] = [:]
        // filtered đã sắp theo ngày -> giữ nguyên thứ tự, chỉ cắt theo tháng.
        for receipt in filtered {
            let comps = calendar.dateComponents([.year, .month], from: receipt.date)
            let key = "\(comps.year ?? 0)-\(comps.month ?? 0)"
            if buckets[key] == nil {
                order.append(key)
                buckets[key] = (title: "Tháng \(comps.month ?? 0)/\(comps.year ?? 0)", items: [])
            }
            buckets[key]?.items.append(receipt)
        }
        return order.map { key in (key: key, title: buckets[key]?.title ?? key, items: buckets[key]?.items ?? []) }
    }

    private func sum(of kind: Classification, in items: [Receipt]) -> Int {
        items.reduce(0) { $0 + ($1.classification == kind ? $1.totalForSums : 0) }
    }

    var body: some View {
        if embedInNavigation {
            NavigationStack { content }
        } else {
            content
        }
    }

    private var content: some View {
        // TỐI ƯU (v0.2): lọc + tìm MỘT lần mỗi lần vẽ (bản cũ gọi lại bộ
        // lọc ~7 lần: đếm, 3 tổng, nhóm tháng… mỗi lần quét cả văn OCR).
        let filtered = computeFiltered()
        let personal = sum(of: .personal, in: filtered)
        let business = sum(of: .business, in: filtered)
        let unknown = sum(of: .unknown, in: filtered)
        return List {
            // Running total của đúng tập đang lọc/tìm (chuẩn Copilot Money).
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tổng \(filtered.count) hoá đơn đang hiện")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 14) {
                        Label(formatMoney(cents: personal), systemImage: "person.fill")
                            .foregroundStyle(Theme.personalColor)
                        Label(formatMoney(cents: business), systemImage: "briefcase.fill")
                            .foregroundStyle(Theme.businessColor)
                    }
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                    if unknown != 0 {
                        Text("Chưa rõ: \(formatMoney(cents: unknown))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if hasActiveFilter {
                        Button("Bỏ mọi bộ lọc") {
                            kindFilter = nil
                            statusFilter = .all
                            yearFilter = nil
                        }
                        .font(.caption)
                    }
                }
            }
            if sortOrder.groupsByMonth {
                ForEach(monthGroups(filtered), id: \.key) { group in
                    Section {
                        ForEach(group.items) { receipt in
                            row(receipt)
                        }
                    } header: {
                        HStack {
                            Text(group.title)
                            Spacer()
                            Text("\(formatMoney(cents: sum(of: .personal, in: group.items))) · \(formatMoney(cents: sum(of: .business, in: group.items)))")
                                .monospacedDigit()
                        }
                    }
                }
            } else {
                Section {
                    ForEach(filtered) { receipt in
                        row(receipt)
                    }
                }
            }
            if let exportError {
                Section {
                    Text(exportError).foregroundStyle(.red).font(.callout)
                }
            }
        }
        .overlay {
            if filtered.isEmpty {
                ContentUnavailableView {
                    Label(onlyNeedsReview ? "Đã phân loại xong hết" : "Chưa có hoá đơn nào khớp",
                          systemImage: onlyNeedsReview ? "checkmark.circle" : "doc.text.magnifyingglass")
                } description: {
                    if !searchText.isEmpty || hasActiveFilter {
                        Text("Thử bỏ bớt bộ lọc hoặc đổi từ khoá.")
                    }
                }
            }
        }
        .navigationTitle(onlyNeedsReview ? "Hộp Chờ Duyệt" : "Hoá Đơn")
        .searchable(text: $searchText, prompt: "Tìm tiệm, món, mục, ghi chú, số tiền…")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    Picker("Loại", selection: $kindFilter) {
                        Text("Mọi loại").tag(Classification?.none)
                        Text("Cá nhân").tag(Classification?.some(.personal))
                        Text("Business").tag(Classification?.some(.business))
                        Text("Chưa rõ").tag(Classification?.some(.unknown))
                    }
                    if !onlyNeedsReview {
                        Picker("Trạng thái", selection: $statusFilter) {
                            ForEach(ReceiptStatusFilter.allCases) { option in
                                Text(option.label).tag(option)
                            }
                        }
                    }
                    Picker("Năm thuế", selection: $yearFilter) {
                        Text("Mọi năm").tag(Int?.none)
                        ForEach(availableYears, id: \.self) { year in
                            Text(String(year)).tag(Int?.some(year))
                        }
                    }
                    Picker("Sắp xếp", selection: $sortOrder) {
                        ForEach(ReceiptSortOrder.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }
                } label: {
                    Label("Lọc", systemImage: hasActiveFilter
                          ? "line.3.horizontal.decrease.circle.fill"
                          : "line.3.horizontal.decrease.circle")
                }
                Button {
                    exportCSV(filtered)
                } label: {
                    Label("Xuất CSV", systemImage: "square.and.arrow.up")
                }
                .disabled(filtered.isEmpty)
            }
        }
        .confirmationDialog(
            "Xoá hẳn hoá đơn \(pendingDelete?.vendor ?? "") và ảnh gốc?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Xoá", role: .destructive) {
                if let receipt = pendingDelete {
                    ReceiptStore.delete(receipt, context: modelContext)
                }
                pendingDelete = nil
            }
            Button("Huỷ", role: .cancel) { pendingDelete = nil }
        }
        .sheet(item: $exportItem) { item in
            ActivityView(items: [item.url])
        }
    }

    @ViewBuilder
    private func row(_ receipt: Receipt) -> some View {
        NavigationLink {
            ReceiptDetailView(receipt: receipt)
        } label: {
            ReceiptRowView(receipt: receipt)
        }
        // v0.2: vuốt nhanh — duyệt ngay / xoá (có hỏi lại).
        .swipeActions(edge: .leading) {
            if receipt.status == .needsReview {
                Button {
                    receipt.status = .reviewed
                    receipt.reviewedAt = Date()
                    try? modelContext.save()
                } label: {
                    Label("Duyệt", systemImage: "checkmark.circle.fill")
                }
                .tint(.green)
            }
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                pendingDelete = receipt
            } label: {
                Label("Xoá", systemImage: "trash")
            }
        }
        .contextMenu {
            if !receipt.imageFileName.isEmpty && ImageStore.fileExists(receipt.imageFileName) {
                ShareLink(item: ImageStore.url(for: receipt.imageFileName)) {
                    Label("Chia sẻ ảnh gốc", systemImage: "square.and.arrow.up")
                }
            }
            Button {
                receipt.excludedFromTotals.toggle()
                try? modelContext.save()
            } label: {
                Label(receipt.excludedFromTotals ? "Tính lại vào tổng" : "Không tính vào tổng (bản trùng)",
                      systemImage: receipt.excludedFromTotals ? "plus.circle" : "minus.circle")
            }
        }
    }

    private func exportCSV(_ list: [Receipt]) {
        exportError = nil
        ExportCenter.cleanExports()
        let dtos = list.map { BackupReceipt($0) }
        let name = "SoHoaDon-\(ExportFormat.stampFormatter.string(from: Date()))"
        do {
            let url = try ExportCenter.writeCSV(dtos, baseName: name)
            exportItem = ExportItem(url: url)
        } catch {
            exportError = "Không tạo được file CSV: \(error.localizedDescription)"
        }
    }
}

// MARK: - Chi tiết hoá đơn

struct ReceiptDetailView: View {
    var receipt: Receipt

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    // REPARSE: cần danh sách đuôi thẻ để áp gợi ý phân loại đúng như
    // ReviewView.save() khi tờ CHƯA từng có quyết định phân loại.
    @Query private var cardTails: [CardTail]
    @State private var selectedKind: Classification
    @State private var selectedCategory: String
    @State private var purposeText: String
    @State private var showDeleteConfirm = false
    @State private var savedNote = false
    @State private var reparsedNote = false
    // IMGFIX: gắn lại ảnh gốc cho tờ bị mất file bằng chứng (mục "Ảnh
    // gốc" chỉ hiện khi tờ không còn file gốc nào tải được).
    @State private var showReattachPicker = false
    @State private var reattachPickerItem: PhotosPickerItem? = nil
    @State private var showReattachImporter = false
    @State private var reattachError: String? = nil
    // SCANPRO: chụp lại bản gốc bằng máy quét tài liệu ngay tại màn
    // Chi Tiết — dùng cho cả tờ đã có ảnh (muốn bản quét phẳng, rõ
    // chữ hơn) lẫn tờ đang thiếu ảnh (nút nằm cạnh 2 nút gắn lại).
    @State private var showRescanCamera = false
    @State private var rescanError: String? = nil
    // v0.2: sửa số liệu SAU khi đã lưu (trước đây chỉ sửa được ở màn
    // Kiểm Lại — lưu rồi thì số sai phải xoá tờ chụp lại).
    @State private var isEditingFields = false
    @State private var editVendor = ""
    @State private var editDate = Date()
    @State private var editSubtotal = ""
    @State private var editTax = ""
    @State private var editTip = ""
    @State private var editTotal = ""
    @State private var editError: String? = nil
    @State private var noteText: String
    @State private var attendeesText: String
    @State private var excludedFromTotals: Bool
    @State private var isReturn: Bool

    init(receipt: Receipt) {
        self.receipt = receipt
        _selectedKind = State(initialValue: receipt.classification)
        _selectedCategory = State(initialValue: receipt.category)
        _purposeText = State(initialValue: receipt.businessPurpose)
        _noteText = State(initialValue: receipt.note)
        _attendeesText = State(initialValue: receipt.mealsAttendees)
        _excludedFromTotals = State(initialValue: receipt.excludedFromTotals)
        _isReturn = State(initialValue: receipt.isReturn)
    }

    private var needsAttendees: Bool {
        selectedCategory == "Ăn Uống (Meals)" || selectedCategory == "Đi Lại (Travel)"
    }

    private var categoryOptions: [String] {
        var options = Categories.list(for: selectedKind)
        if !selectedCategory.isEmpty && !options.contains(selectedCategory) {
            options.append(selectedCategory)
        }
        return options
    }

    // REPARSE: nút "Đọc lại" chỉ hiện khi còn gì để đọc lại (có văn bản
    // thô đã lưu) VÀ tờ thuộc thế hệ bộ đọc cũ (dấu parserVersion khác
    // bản hiện hành — gồm cả dấu rỗng của bản ghi trước WP2) hoặc tờ
    // vẫn đang nằm ở Hộp Chờ. Tờ đã duyệt + dấu hiện hành thì không
    // hiện: đọc lại không thêm thông tin gì cho nó.
    // SCANPRO: máy ảo / máy không có camera quét tài liệu thì nút
    // chụp lại bị khoá (đúng luật ScanView đang áp ở tab CHỤP).
    private var documentCameraSupported: Bool {
        VNDocumentCameraViewController.isSupported
    }

    private var canReparse: Bool {
        !receipt.ocrRawText.isEmpty
            && (receipt.parserVersion != currentParserVersion
                || receipt.status == .needsReview)
    }

    /// v0.2: thẻ đầu trang — tiệm, SỐ TIỀN LỚN, ngày, loại, trạng thái:
    /// điều anh cần biết nhất nằm ngay trên cùng, không phải cuộn tìm.
    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: Categories.icon(for: receipt.category))
                    .font(.title3)
                    .foregroundStyle(receipt.classification.color)
                    .frame(width: 40, height: 40)
                    .glassEffect(.regular.tint(receipt.classification.color.opacity(0.2)), in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(receipt.vendor.isEmpty ? "(Chưa rõ tiệm)" : receipt.vendor)
                        .font(.headline)
                        .lineLimit(2)
                    Text(receipt.date, format: .dateTime.weekday(.wide).day().month().year().hour().minute())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            Text(formatMoney(optionalCents: receipt.totalCents))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .strikethrough(receipt.excludedFromTotals)
            HStack(spacing: 8) {
                ClassificationBadge(kind: receipt.classification, cardLast4: receipt.cardLast4)
                if receipt.status == .needsReview {
                    Label("Chờ duyệt", systemImage: "tray.full.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                } else {
                    Label("Đã duyệt", systemImage: "checkmark.seal.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                }
                if receipt.isReturn {
                    Label("Trả hàng", systemImage: "arrow.uturn.backward")
                        .font(.caption.bold())
                        .foregroundStyle(.purple)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }

    var body: some View {
        List {
            Section {
                headerCard
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
            }

            if ImageStore.fileExists(receipt.imageFileName) {
                Section("Ảnh gốc (bằng chứng)") {
                    // v0.2: tải nền + cache, chạm để phóng to xem từng chữ.
                    EvidenceImageView(fileName: receipt.imageFileName)
                    let extraPages = receipt.evidenceFileNames.filter { $0 != receipt.imageFileName && ImageStore.fileExists($0) }
                    if !extraPages.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(Array(extraPages.enumerated()), id: \.element) { index, name in
                                    EvidencePageButton(fileName: name, index: index + 1)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    ShareLink(item: ImageStore.url(for: receipt.imageFileName)) {
                        Label("Chia sẻ / lưu ảnh gốc ra ngoài", systemImage: "square.and.arrow.up")
                    }
                    // SCANPRO: tờ giấy còn trong tay thì chụp lại thành
                    // bản quét phẳng, tương phản cao, rõ chữ (như máy
                    // scan chuyên nghiệp) ngay tại đây — thay cho ảnh
                    // đang hiển thị. File cũ không bị xoá: nó lùi vào
                    // originalImageFileNames giữ dấu vết bằng chứng
                    // (xem applyRescannedOriginal).
                    Button {
                        rescanError = nil
                        showRescanCamera = true
                    } label: {
                        Label("Chụp lại bản gốc (quét như máy scan)", systemImage: "doc.viewfinder")
                    }
                    .disabled(!documentCameraSupported)
                    Text("Chụp lại chỉ thay ẢNH bằng chứng — số liệu của tờ giữ nguyên (muốn đọc lại số, anh dùng nút Đọc lại ở mục Bộ đọc).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if !documentCameraSupported {
                        Text("Máy này không hỗ trợ quét tài liệu (thường là máy ảo) — anh dùng các nút gắn lại ảnh có sẵn.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let rescanError {
                        Text(rescanError)
                            .font(.callout)
                            .foregroundStyle(.red)
                    }
                }
            } else if !receiptHasOriginalImage(receipt) {
                // IMGFIX: trước đây thiếu ảnh là app IM LẶNG (không mục
                // ảnh, không cờ). Nay hiện mục gắn lại tại đúng vị trí
                // của mục ảnh, kèm cờ trong "Cần kiểm lại" (receiptFlags).
                // Điều kiện dùng receiptHasOriginalImage (mọi file gốc
                // đều không tải được) — không chỉ imageFileName — để tờ
                // còn PDF gốc trong originalImageFileNames không bị báo
                // thiếu oan. Gắn xong, imageFileName tải được -> thân
                // màn tự vẽ lại thành mục "Ảnh gốc (bằng chứng)".
                Section("Ảnh gốc") {
                    Text("Tờ này đang thiếu file ảnh gốc. Hoá đơn cần ảnh gốc làm bằng chứng (để trình accountant) — anh gắn lại ảnh chụp / file tải về của đúng tờ này:")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button {
                        reattachError = nil
                        showReattachPicker = true
                    } label: {
                        Label("Gắn lại ảnh gốc từ thư viện ảnh", systemImage: "photo.on.rectangle.angled")
                    }
                    Button {
                        reattachError = nil
                        showReattachImporter = true
                    } label: {
                        Label("Gắn lại từ Files (ảnh / PDF)", systemImage: "folder")
                    }
                    // SCANPRO: tờ giấy còn trong tay thì chụp lại ngay
                    // bằng máy quét tài liệu — bản quét phẳng, rõ chữ
                    // thành file gốc mới, cờ "Thiếu ảnh gốc" tự mất.
                    Button {
                        rescanError = nil
                        showRescanCamera = true
                    } label: {
                        Label("Chụp lại bản gốc (quét như máy scan)", systemImage: "doc.viewfinder")
                    }
                    .disabled(!documentCameraSupported)
                    if let rescanError {
                        Text(rescanError)
                            .font(.callout)
                            .foregroundStyle(.red)
                    }
                    if let reattachError {
                        Text(reattachError)
                            .font(.callout)
                            .foregroundStyle(.red)
                    }
                }
            }

            if isEditingFields {
                Section {
                    TextField("Tiệm / Vendor", text: $editVendor)
                    DatePicker("Ngày", selection: $editDate, displayedComponents: [.date, .hourAndMinute])
                    editMoneyRow("Subtotal", $editSubtotal)
                    editMoneyRow("Thuế (Tax)", $editTax)
                    editMoneyRow("Tip", $editTip)
                    editMoneyRow("TỔNG (Total)", $editTotal)
                    if !receipt.taxLines.isEmpty {
                        Text("Sửa ô thuế khác tổng các dòng thuế đã đọc thì app bỏ chi tiết từng dòng thuế, chỉ giữ tổng thuế anh nhập.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let editError {
                        Text(editError).font(.callout).foregroundStyle(.red)
                    }
                    HStack {
                        Button("Huỷ") { isEditingFields = false; editError = nil }
                            .buttonStyle(.bordered)
                        Spacer()
                        Button("Lưu số liệu") { commitFieldEdits() }
                            .buttonStyle(.borderedProminent)
                    }
                } header: {
                    Text("Sửa số liệu")
                } footer: {
                    Text("Trường anh sửa tay được ghi nhận riêng (phân biệt số máy đọc với số anh nhập).")
                }
            } else {
            Section {
                LabeledContent("Tiệm", value: receipt.vendor.isEmpty ? "—" : receipt.vendor)
                // WP5 bước 3: bằng chứng liên hệ tiệm ĐÃ LƯU (model WP2) —
                // chỉ hiện khi có dữ liệu; bản ghi cũ (trước WP5) để trống
                // nên không đổi hành vi hiển thị.
                if !receipt.vendorAddress.isEmpty {
                    LabeledContent("Địa chỉ tiệm", value: receipt.vendorAddress)
                }
                if let phone = receipt.vendorPhone {
                    LabeledContent("Điện thoại tiệm", value: phone)
                }
                if let store = receipt.storeNumber {
                    LabeledContent("Mã cửa hàng", value: store)
                }
                LabeledContent("Ngày") {
                    Text(receipt.date, format: .dateTime.day().month().year().hour().minute())
                }
                LabeledContent("Subtotal") { moneyText(receipt.subtotalCents) }
                // WP2 bước 2: có dòng thuế riêng (taxLines) thì hiện TỪNG dòng
                // như in trên giấy (nhãn + thuế suất) + dòng tổng thuế lấy từ
                // helper taxTotalCents; chưa có thì giữ nguyên dòng thuế gộp
                // của Build 1 (bản ghi cũ không đổi hành vi hiển thị).
                if receipt.taxLines.isEmpty {
                    LabeledContent("Thuế") { moneyText(receipt.taxCents) }
                } else {
                    ForEach(receipt.taxLines.sorted { $0.sortIndex < $1.sortIndex }) { line in
                        LabeledContent(line.label + (line.rateText.map { " (\($0)%)" } ?? "")) {
                            moneyText(line.amountCents)
                        }
                    }
                    LabeledContent("Thuế (tổng)") { moneyText(receipt.taxTotalCents) }
                }
                if let tip = receipt.tipAmountCents {
                    LabeledContent("Tip") { moneyText(tip) }
                }
                LabeledContent("TỔNG") { moneyText(receipt.totalCents).bold() }
                if let last4 = receipt.cardLast4 {
                    LabeledContent("Thẻ", value: "\(receipt.cardBrand ?? "Thẻ") •• \(last4)")
                }
                if let key = receipt.dedupeKey {
                    LabeledContent("Mã chống trùng") {
                        Text(key).font(.caption).foregroundStyle(.secondary)
                    }
                }
                LabeledContent("Bản bộ đọc của app") {
                    Text(currentParserVersion).font(.caption).foregroundStyle(.secondary)
                }
                if !receipt.userEnteredFieldNames.isEmpty {
                    LabeledContent("Anh sửa tay") {
                        Text(receipt.userEnteredFieldNames.map(fieldLabel).joined(separator: ", "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Button {
                    beginFieldEdits()
                } label: {
                    Label("Sửa số liệu (tiệm, ngày, tiền)", systemImage: "pencil")
                }
            } header: {
                Text("Thông tin")
            }
            }

            // REPARSE: đọc lại tờ cũ bằng bộ đọc hiện hành, cập nhật số
            // TẠI CHỖ trên chính bản ghi này (xem reparseReceipt()).
            if canReparse {
                Section("Bộ đọc") {
                    Button { reparseReceipt() } label: {
                        Label("Đọc lại bằng bộ đọc hiện tại", systemImage: "arrow.clockwise")
                    }
                    Text("Tờ này do \(receipt.parserVersion.isEmpty ? "bộ đọc đời đầu" : "bộ đọc \(receipt.parserVersion)") sinh ra; bộ đọc hiện tại là \(currentParserVersion). Đọc lại chạy bộ đọc hiện tại trên văn bản đã lưu và cập nhật số tại chỗ. Phân loại anh đã chọn và ghi chú mục đích được giữ nguyên.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if reparsedNote {
                        Text("Đã đọc lại ✓ — số đã cập nhật theo bộ đọc hiện tại")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }
            }

            // F3 (WP1): văn bản đọc thô đã lưu — chỉ hiện khi có chữ (CODE-AUDIT
            // F3 mục 2). WP3 đóng F3 mục 3: nhãn trung thực theo nguồn —
            // hoá đơn nạp từ PDF lớp chữ thì ghi "Văn bản trong PDF", còn
            // lại là "Văn bản OCR gốc" (mặc định của component).
            if !receipt.ocrRawText.isEmpty {
                Section {
                    RawTextDisclosure(text: receipt.ocrRawText,
                                      title: rawTextTitle(sourceType: receipt.sourceType,
                                                           isPDFTextLayer: receipt.rawTextFromPDFTextLayer))
                }
            }

            let flags = receiptFlags(receipt)
            if !flags.isEmpty {
                Section("Cần kiểm lại") {
                    ForEach(flags, id: \.self) { flag in
                        Label(flag, systemImage: "exclamationmark.triangle.fill")
                            .font(.callout)
                            .foregroundStyle(.orange)
                    }
                }
            }

            Section("Phân loại") {
                ClassificationBadge(kind: receipt.classification, cardLast4: receipt.cardLast4)
                if !receipt.classificationReason.isEmpty {
                    Text(receipt.classificationReason)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Picker("Loại", selection: $selectedKind) {
                    Text("CÁ NHÂN").tag(Classification.personal)
                    Text("BUSINESS").tag(Classification.business)
                    Text("CHƯA RÕ").tag(Classification.unknown)
                }
                .pickerStyle(.segmented)
                Picker("Mục", selection: $selectedCategory) {
                    ForEach(categoryOptions, id: \.self) { option in
                        Label(option, systemImage: Categories.icon(for: option)).tag(option)
                    }
                }
                if selectedKind == .business {
                    TextField("Mục đích business (mua để làm gì)", text: $purposeText, axis: .vertical)
                    if needsAttendees {
                        TextField("Ăn/đi với ai, quan hệ business", text: $attendeesText, axis: .vertical)
                    }
                }
                TextField("Ghi chú (tìm kiếm được)", text: $noteText, axis: .vertical)
                Button("Lưu thay đổi") { saveChanges() }
                if savedNote {
                    Text("Đã lưu ✓").font(.caption).foregroundStyle(.green)
                }
            }

            if !receipt.items.isEmpty {
                Section("Từng món (\(receipt.items.count))") {
                    ForEach(receipt.items.sorted { $0.sortIndex < $1.sortIndex }) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name).font(.callout)
                                Text("SL \(item.qty)" + (item.taxFlag.map { " · cờ \($0)" } ?? ""))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(formatMoney(optionalCents: item.amountCents))
                                .font(.callout)
                                .monospacedDigit()
                        }
                    }
                }
            }

            Section {
                Toggle(isOn: $excludedFromTotals) {
                    Label("Không tính vào tổng (bản trùng)", systemImage: "minus.circle")
                }
                .onChange(of: excludedFromTotals) { _, newValue in
                    receipt.excludedFromTotals = newValue
                    try? modelContext.save()
                }
                Toggle(isOn: $isReturn) {
                    Label("Hoá đơn trả hàng / hoàn tiền", systemImage: "arrow.uturn.backward.circle")
                }
                .onChange(of: isReturn) { _, newValue in
                    receipt.isReturn = newValue
                    try? modelContext.save()
                }
            } footer: {
                Text("Tờ không tính vào tổng vẫn được giữ làm bằng chứng, chỉ không cộng vào các con số tổng và báo cáo.")
            }

            Section {
                if receipt.status == .needsReview {
                    Button {
                        receipt.status = .reviewed
                        receipt.reviewedAt = Date()
                        try? modelContext.save()
                    } label: {
                        Label("Duyệt — đã kiểm, cho vào sổ chính thức", systemImage: "checkmark.circle.fill")
                    }
                } else {
                    Label("Đã duyệt ✓", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                }
                Button(role: .destructive) { showDeleteConfirm = true } label: {
                    Label("Xoá hoá đơn này", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Chi Tiết Hoá Đơn")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        beginFieldEdits()
                    } label: {
                        Label("Sửa số liệu", systemImage: "pencil")
                    }
                    if ImageStore.fileExists(receipt.imageFileName) {
                        ShareLink(item: ImageStore.url(for: receipt.imageFileName)) {
                            Label("Chia sẻ ảnh gốc", systemImage: "square.and.arrow.up")
                        }
                    }
                    Divider()
                    Button(role: .destructive) { showDeleteConfirm = true } label: {
                        Label("Xoá hoá đơn", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .confirmationDialog("Xoá hẳn hoá đơn này và ảnh gốc?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Xoá", role: .destructive) {
                // v0.2: xoá MỌI file bằng chứng của tờ (bản cũ để sót PDF
                // gốc / bản quét lại thành file mồ côi chiếm dung lượng).
                ReceiptStore.delete(receipt, context: modelContext)
                dismiss()
            }
            Button("Huỷ", role: .cancel) {}
        }
        // IMGFIX: hai ngõ gắn lại ảnh gốc — bám đúng mẫu ScanView đang
        // dùng (PhotosPicker cho ảnh; fileImporter chọn FILE, không
        // chọn thư mục — bài học Test 0 ở TEAM.md).
        .photosPicker(isPresented: $showReattachPicker, selection: $reattachPickerItem, matching: .images)
        .onChange(of: reattachPickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    attachReattachedImage(image)
                } else {
                    reattachError = "Không mở được ảnh đã chọn."
                }
                reattachPickerItem = nil
            }
        }
        .fileImporter(isPresented: $showReattachImporter,
                      allowedContentTypes: [.pdf, .jpeg, .png, .heic],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    attachReattachedFile(url: url)
                }
            case .failure(let error):
                reattachError = "Không nạp được file: \(error.localizedDescription)"
            }
        }
        // SCANPRO: mở máy quét tài liệu toàn màn hình — bám đúng mẫu
        // tab CHỤP (DocumentCameraView của ScanView, fullScreenCover +
        // ignoresSafeArea). Huỷ quét = đóng, KHÔNG đổi gì trên bản ghi.
        .fullScreenCover(isPresented: $showRescanCamera) {
            DocumentCameraView(
                onScan: { scan in
                    showRescanCamera = false
                    applyRescannedOriginal(scan: scan)
                },
                onCancel: { showRescanCamera = false },
                onError: { error in
                    showRescanCamera = false
                    rescanError = "Quét thất bại: \(error.localizedDescription)"
                }
            )
            .ignoresSafeArea()
        }
    }

    private func moneyText(_ cents: Int?) -> Text {
        Text(formatMoney(optionalCents: cents)).monospacedDigit()
    }

    private func editMoneyRow(_ title: String, _ binding: Binding<String>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0.00", text: binding)
                .keyboardType(.numbersAndPunctuation)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 120)
        }
    }

    private func fieldLabel(_ key: String) -> String {
        switch key {
        case "vendor": return "tiệm"
        case "date": return "ngày"
        case "subtotal": return "subtotal"
        case "tax": return "thuế"
        case "tip": return "tip"
        case "total": return "tổng"
        default: return key
        }
    }

    private func beginFieldEdits() {
        editVendor = receipt.vendor
        editDate = receipt.date
        editSubtotal = centsToDollarsText(receipt.subtotalCents)
        editTax = centsToDollarsText(receipt.taxTotalCents)
        editTip = centsToDollarsText(receipt.tipAmountCents)
        editTotal = centsToDollarsText(receipt.totalCents)
        editError = nil
        isEditingFields = true
    }

    /// Ô tiền: rỗng -> nil (chưa có số); gõ sai -> báo lỗi, không lưu.
    private func parseMoneyField(_ text: String, name: String) -> (ok: Bool, cents: Int?) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return (true, nil) }
        guard let cents = dollarsTextToCents(trimmed) else {
            editError = "Ô \(name) không phải số tiền hợp lệ (vd 216.80)."
            return (false, nil)
        }
        return (true, cents)
    }

    private func commitFieldEdits() {
        let subtotal = parseMoneyField(editSubtotal, name: "Subtotal")
        let tax = parseMoneyField(editTax, name: "Thuế")
        let tip = parseMoneyField(editTip, name: "Tip")
        let total = parseMoneyField(editTotal, name: "Tổng")
        guard subtotal.ok, tax.ok, tip.ok, total.ok else { return }
        if let t = total.cents, t < 0, !receipt.isReturn {
            editError = "Tổng âm chỉ hợp lệ với hoá đơn trả hàng — anh bật \"Hoá đơn trả hàng\" trước."
            return
        }
        var changed: [String] = []
        let vendor = editVendor.trimmingCharacters(in: .whitespaces)
        if vendor != receipt.vendor { receipt.vendor = vendor; changed.append("vendor") }
        if editDate != receipt.date {
            receipt.date = editDate
            receipt.retentionUntil = Receipt.retentionDate(forTaxYear: receipt.taxYear)
            changed.append("date")
        }
        if subtotal.cents != receipt.subtotalCents { receipt.subtotalCents = subtotal.cents; changed.append("subtotal") }
        if tax.cents != receipt.taxTotalCents {
            // Tổng thuế mới khác Σ dòng thuế đã đọc -> bỏ chi tiết dòng
            // (cùng luật màn Kiểm Lại: không giữ cơ cấu thuế không còn đúng).
            for line in receipt.taxLines { modelContext.delete(line) }
            receipt.taxCents = tax.cents
            changed.append("tax")
        }
        if tip.cents != receipt.tipAmountCents { receipt.tipAmountCents = tip.cents; changed.append("tip") }
        if total.cents != receipt.totalCents { receipt.totalCents = total.cents; changed.append("total") }
        var fields = receipt.userEnteredFieldNames
        for key in changed where !fields.contains(key) { fields.append(key) }
        receipt.userEnteredFieldNames = fields
        try? modelContext.save()
        isEditingFields = false
        editError = nil
    }

    // IMGFIX: hạ cánh file gắn lại vào CHÍNH bản ghi này. imageFileName
    // luôn trỏ tới file vừa gắn (đó là file màn Chi Tiết hiển thị qua
    // ImageStore.load — kể cả .pdf, load tự render trang 1 như tờ nạp
    // PDF từ đầu). originalImageFileNames chỉ được nạp khi đang rỗng
    // (tờ đời cũ chưa có danh sách); đã có danh sách thì KHÔNG chắp
    // thêm — allOriginalImageFileNames đã gộp imageFileName vào đầu
    // danh sách bằng chứng, và giữ nguyên danh sách cũ là giữ nguyên
    // lịch sử bằng chứng của tờ. Lưu context xong, thân màn tự vẽ lại:
    // mục "Ảnh gốc" nhường chỗ cho mục "Ảnh gốc (bằng chứng)" và cờ
    // "Thiếu ảnh gốc" tự mất (receiptFlags tính lại theo file mới).
    private func attachReattachedOriginal(named name: String) {
        receipt.imageFileName = name
        if receipt.originalImageFileNames.isEmpty {
            receipt.originalImageFileNames = [name]
        }
        try? modelContext.save()
        reattachError = nil
    }

    /// Đường ảnh (thư viện ảnh, hoặc file ảnh từ Files): lưu JPEG qua
    /// đúng ImageStore.saveJPEG như mọi đường nạp — lưu hỏng thì báo
    /// lỗi thật, không gán tên file ma vào bản ghi.
    private func attachReattachedImage(_ image: UIImage) {
        guard let name = ImageStore.saveJPEG(image) else {
            reattachError = "Không lưu được ảnh gốc vào máy — anh kiểm tra dung lượng trống giúp."
            return
        }
        attachReattachedOriginal(named: name)
    }

    /// Đường file từ Files: bám kỷ luật đường nạp file của ScanView —
    /// mở quyền truy cập bảo mật, đọc ĐỒNG BỘ trong cùng lượt gọi, đóng
    /// ngay. PDF lưu NGUYÊN BYTE qua ImageStore.saveFile (như đường nạp
    /// PDF của WP3) để bằng chứng giữ đúng dạng file mà màn Chi Tiết
    /// render được; ảnh thì rẽ sang đường JPEG ở trên.
    private func attachReattachedFile(url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            reattachError = "Không đọc được file \(url.lastPathComponent)."
            return
        }
        if url.pathExtension.lowercased() == "pdf" {
            guard let name = ImageStore.saveFile(data: data, fileExtension: "pdf") else {
                reattachError = "Không lưu được file PDF gốc vào máy — anh kiểm tra dung lượng trống giúp."
                return
            }
            attachReattachedOriginal(named: name)
        } else if let image = UIImage(data: data) {
            attachReattachedImage(image)
        } else {
            reattachError = "File \(url.lastPathComponent) không phải PDF hay ảnh đọc được."
        }
    }

    // SCANPRO: hạ cánh bản quét lại vào CHÍNH bản ghi này. GIỚI HẠN
    // CÓ CHỦ ĐÍCH: chụp lại CHỈ thay bằng chứng ảnh — KHÔNG chạy OCR,
    // KHÔNG đổi số liệu, ocrRawText giữ nguyên (nút "Đọc lại" ở mục
    // Bộ đọc là đường duy nhất đổi số, và nó đọc từ ocrRawText đó).
    //
    // - Trang 1 -> ImageStore.saveJPEG(quality: 0.9) -> imageFileName
    //   MỚI (màn Chi Tiết hiển thị file này).
    // - File chính cũ (khác rỗng) KHÔNG bị xoá: đưa vào
    //   originalImageFileNames giữ dấu vết bằng chứng; các trang
    //   quét thêm (2+) nối tiếp vào đó.
    // - Toàn vẹn: mọi trang phải lưu thành công mới hạ cánh; trang
    //   nào lưu hỏng -> xoá các file vừa lưu dở, bản ghi giữ nguyên
    //   bộ bằng chứng cũ, báo lỗi thật — không để bản ghi trỏ tới
    //   bộ bằng chứng nửa vời.
    private func applyRescannedOriginal(scan: VNDocumentCameraScan) {
        guard scan.pageCount > 0 else {
            rescanError = "Chưa chụp được trang nào — anh thử lại giúp."
            return
        }
        var newNames: [String] = []
        for page in 0..<scan.pageCount {
            guard let name = ImageStore.saveJPEG(scan.imageOfPage(at: page), quality: 0.9) else {
                for saved in newNames { ImageStore.delete(fileName: saved) }
                rescanError = "Không lưu được bản quét vào máy — anh kiểm tra dung lượng trống giúp."
                return
            }
            newNames.append(name)
        }
        var evidence = receipt.originalImageFileNames
        let oldMain = receipt.imageFileName
        if !oldMain.isEmpty && !evidence.contains(oldMain) {
            evidence.append(oldMain)
        }
        for name in newNames.dropFirst() where !evidence.contains(name) {
            evidence.append(name)
        }
        receipt.originalImageFileNames = evidence
        receipt.imageFileName = newNames[0]
        try? modelContext.save()
        rescanError = nil
    }

    // REPARSE: hạ cánh kết quả đọc lại vào CHÍNH bản ghi này, theo đúng
    // ánh xạ ReviewView.save() dùng cho hoá đơn mới — trừ các điểm giữ
    // nguyên quyết định/bằng chứng của người dùng (ghi rõ từng điểm):
    //
    // CẬP NHẬT (máy đọc): vendor + địa chỉ/điện thoại/mã cửa hàng, ngày
    // (chỉ khi bộ đọc tìm thấy — save() ghi ngày anh chốt trên lịch;
    // đọc lại không có lịch nên KHÔNG bao giờ ghi đè ngày đã lưu bằng
    // "hôm nay" khi bộ đọc trượt), subtotal/thuế/tổng, items và
    // taxLines (thay cả cụm), thẻ + paymentMethod, 3 độ tin cậy,
    // dedupeKey (chỉ khi bộ đọc sinh được khoá mới — không xoá khoá cũ
    // khi bộ đọc trượt), parserVersion -> bản hiện hành, status tính
    // lại đúng công thức save().
    //
    // GIỮ NGUYÊN (người dùng/bằng chứng): stableID, createdAt,
    // imageFileName + originalImageFileNames (ảnh gốc), sourceType +
    // sourceFileName, transactionRef (save() suy nó từ dedupeKey cho
    // bản ghi MỚI; bản ghi cũ giữ mã giao dịch đã lưu, không suy lại),
    // ocrRawText (chính là đầu vào của lần đọc này — bằng chứng gốc,
    // không ghi đè bằng bản đã chuẩn hoá của parser), businessPurpose,
    // và phân loại + mục nếu anh ĐÃ có quyết định (xem dưới).
    private func reparseReceipt() {
        let result = ReceiptParser.reparse(storedText: receipt.ocrRawText)

        // --- Trường máy đọc, ánh xạ như save() ---
        receipt.vendor = result.vendor ?? ""
        receipt.vendorAddress = result.vendorAddress ?? ""
        receipt.vendorPhone = result.vendorPhone
        receipt.storeNumber = result.storeNumber
        if let date = result.date {
            receipt.date = date
        }
        receipt.subtotalCents = result.subtotalCents
        receipt.totalCents = result.totalCents
        // Dòng thuế riêng theo đúng luật WP2 của save(): chỉ lưu chi
        // tiết dòng khi tổng thuế "đã duyệt" khớp Σ dòng máy đọc. Đọc
        // lại không có tay anh sửa giữa chừng, nên tổng đã duyệt chính
        // là Σ dòng của bộ đọc -> có dòng thuế thì lưu cả cụm và
        // taxCents = Σ dòng; không có dòng nào thì taxCents = nil
        // (chưa đọc được) như save() khi ô thuế để trống — không gộp
        // hai nghĩa nil/0.
        let persistTaxLines = !result.taxes.isEmpty
        receipt.taxCents = persistTaxLines ? result.taxTotalCents : nil
        let oldTaxLines = receipt.taxLines
        for line in oldTaxLines { modelContext.delete(line) }
        if persistTaxLines {
            for (index, parsedTax) in result.taxes.enumerated() {
                let line = TaxLine()
                line.label = parsedTax.label
                line.rateText = parsedTax.rateText
                line.amountCents = parsedTax.amountCents
                line.sortIndex = index
                line.receipt = receipt
                modelContext.insert(line)
            }
        }
        // Items: thay cả cụm như taxLines (bản ghi cũ giữ items của bộ
        // đọc cũ sẽ lẫn hai thế hệ số trong cùng một tờ).
        let oldItems = receipt.items
        for item in oldItems { modelContext.delete(item) }
        for (index, parsed) in result.items.enumerated() {
            let item = LineItem()
            item.name = parsed.name
            item.qty = parsed.qty
            item.unitPriceCents = parsed.unitPriceCents
            item.amountCents = parsed.amountCents
            item.taxFlag = parsed.taxFlag
            item.itemCode = parsed.itemCode
            item.sortIndex = index
            item.receipt = receipt
            modelContext.insert(item)
        }
        receipt.cardLast4 = result.cardLast4
        receipt.cardBrand = result.cardBrand
        // Như save(): có đuôi thẻ -> trả bằng thẻ, không có -> .unknown,
        // không bao giờ đoán tiền mặt.
        receipt.paymentMethod = (result.cardLast4?.isEmpty == false) ? .card : .unknown
        if let key = result.dedupeKey {
            receipt.dedupeKey = key
        }
        receipt.vendorConfidence = result.vendorConfidence
        receipt.dateConfidence = result.dateConfidence
        receipt.totalConfidence = result.totalConfidence

        // --- Phân loại: quyết định của anh thắng gợi ý ---
        // Đã có quyết định (loại khác "chưa rõ", hoặc chính tay anh đổi
        // trong màn này) thì giữ nguyên loại + lý do + mục: snapshot
        // phân loại là của anh, kể cả khi sổ thẻ đã đổi về sau. Chưa có
        // quyết định nào thì áp gợi ý theo thẻ đúng như save() (kèm
        // chỉnh mục về mặc định của loại mới nếu mục cũ không thuộc
        // danh sách của loại đó — cùng luật applySuggestionOnce).
        let userDecided = receipt.classification != .unknown
            || receipt.classificationReason == "Anh đổi tay trong chi tiết hoá đơn"
        if !userDecided {
            let suggestion = suggestClassification(cardLast4: result.cardLast4,
                                                   cardBrand: result.cardBrand,
                                                   tails: cardTails)
            receipt.classification = suggestion.0
            receipt.classificationReason = suggestion.1
            if !Categories.list(for: receipt.classification).contains(receipt.category) {
                receipt.category = Categories.defaultValue(for: receipt.classification)
            }
        }

        // --- Trạng thái: đúng công thức Hộp Chờ của save() ---
        let stillNeedsReview = receipt.classification == .unknown
            || receipt.totalCents == nil
            || !result.warnings.isEmpty
            || (receipt.classification == .business
                && receipt.businessPurpose.trimmingCharacters(in: .whitespaces).isEmpty)
        receipt.status = stillNeedsReview ? .needsReview : .reviewed
        receipt.parserVersion = currentParserVersion

        try? modelContext.save()
        // Vẽ lại theo số mới: đồng bộ 3 state của khối Phân loại về đúng
        // giá trị vừa hạ cánh (kể cả khi gợi ý vừa đổi loại/mục).
        selectedKind = receipt.classification
        selectedCategory = receipt.category
        purposeText = receipt.businessPurpose
        reparsedNote = true
    }

    private func saveChanges() {
        let kindChanged = selectedKind != receipt.classification
        receipt.classification = selectedKind
        if kindChanged {
            receipt.classificationReason = "Anh đổi tay trong chi tiết hoá đơn"
        }
        if kindChanged || receipt.category != selectedCategory || receipt.scheduleCLine == nil {
            receipt.scheduleCLine = selectedKind == .business
                ? Categories.scheduleCLine(forCategory: selectedCategory)
                : nil
        }
        receipt.category = selectedCategory
        receipt.businessPurpose = purposeText
        receipt.mealsAttendees = attendeesText
        receipt.note = noteText
        try? modelContext.save()
        savedNote = true
    }
}

// MARK: - Màn Review sau khi quét (kiểm / sửa / lưu)

struct ReviewView: View {
    var draft: ScanDraft
    /// v0.2: số tờ còn chờ đọc sau tờ này (quét nhiều tờ / nạp nhiều file).
    var remainingInQueue: Int = 0
    var onDone: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var cardTails: [CardTail]

    @State private var vendorText: String
    @State private var dateValue: Date
    @State private var subtotalText: String
    @State private var taxText: String
    @State private var totalText: String
    @State private var selectedKind: Classification = .unknown
    @State private var reasonText: String = ""
    @State private var selectedCategory: String
    @State private var purposeText: String = ""
    @State private var suggestionApplied = false
    @State private var showDuplicateAlert = false
    @State private var duplicateCount = 0
    @State private var duplicateByKey = true
    @State private var noteText = ""
    @State private var showDiscardConfirm = false

    init(draft: ScanDraft, remainingInQueue: Int = 0, onDone: @escaping () -> Void) {
        self.draft = draft
        self.remainingInQueue = remainingInQueue
        self.onDone = onDone
        let r = draft.result
        _vendorText = State(initialValue: r.vendor ?? "")
        _dateValue = State(initialValue: r.date ?? Date())
        _subtotalText = State(initialValue: centsToDollarsText(r.subtotalCents))
        _taxText = State(initialValue: r.taxes.isEmpty ? "" : centsToDollarsText(r.taxTotalCents))
        _totalText = State(initialValue: centsToDollarsText(r.totalCents))
        _selectedCategory = State(initialValue: Categories.defaultValue(for: .unknown))
    }

    private var categoryOptions: [String] {
        var options = Categories.list(for: selectedKind)
        if !options.contains(selectedCategory) { options.append(selectedCategory) }
        return options
    }

    var body: some View {
        NavigationStack {
            List {
                if remainingInQueue > 0 {
                    Section {
                        Label("Còn \(remainingInQueue) tờ chờ kiểm sau tờ này", systemImage: "square.stack.3d.up")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                if ImageStore.fileExists(draft.imageFileName) {
                    Section {
                        EvidenceImageView(fileName: draft.imageFileName, maxHeight: 220)
                        if draft.originalFileNames.count > 1 {
                            Text("\(draft.originalFileNames.count) trang được lưu làm bằng chứng.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                // F3 (WP1): văn bản đọc thô ngay dưới bằng chứng gốc (CODE-AUDIT
                // F3 mục 1). Đường OCR luôn có chữ mới tạo được draft; đường PDF
                // lớp chữ cũng luôn có chữ (không có chữ thì đã rẽ render->OCR).
                // Vẫn giữ guard rỗng cho đối xứng với màn Chi Tiết.
                // WP3 đóng F3 mục 3: nhãn theo nguồn nạp như màn Chi Tiết.
                if !draft.result.rawText.isEmpty {
                    Section {
                        RawTextDisclosure(text: draft.result.rawText,
                                          title: rawTextTitle(sourceType: draft.sourceType,
                                                               isPDFTextLayer: draft.rawTextIsPDFTextLayer))
                    }
                }

                if !draft.result.warnings.isEmpty {
                    Section("Anh kiểm tra giúp") {
                        ForEach(draft.result.warnings, id: \.self) { warning in
                            Label(warning, systemImage: "exclamationmark.triangle.fill")
                                .font(.callout)
                                .foregroundStyle(.orange)
                        }
                    }
                }

                Section("Thông tin đọc được") {
                    TextField("Tiệm / Vendor", text: $vendorText)
                    DatePicker("Ngày", selection: $dateValue, displayedComponents: [.date, .hourAndMinute])
                    HStack {
                        Text("Subtotal")
                        Spacer()
                        moneyField($subtotalText)
                    }
                    HStack {
                        Text("Thuế (Tax)")
                        Spacer()
                        moneyField($taxText)
                    }
                    HStack {
                        Text("TỔNG (Total)").bold()
                        Spacer()
                        moneyField($totalText)
                    }
                    if draft.result.totalConfidence > 0 {
                        Text("Độ tin cậy của tổng tiền: \(Int(draft.result.totalConfidence * 100))%")
                            .font(.caption)
                            .foregroundStyle(draft.result.totalConfidence < 0.85 ? .orange : .secondary)
                    }
                    // WP5 bước 3: nguồn tên tiệm + gợi ý nấc 3 (WP5-SPEC mục
                    // 3/5/6) — nhãn nhỏ dưới các số tiền, KHÔNG che số; cảnh
                    // báo chữ vẫn đi qua mục "Anh kiểm tra giúp" ở trên như
                    // cũ, khối này chỉ cho anh thấy tên tiệm ĐẾN TỪ ĐÂU và
                    // bằng chứng liên hệ trích được để đối chiếu khi sửa tay.
                    if let sourceText = vendorSourceText(draft.result.vendorSource) {
                        Text(sourceText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if draft.result.vendor == nil, let suggestion = draft.result.vendorSuggestion {
                        Text("Chưa rõ tiệm — gợi ý từ món đặc trưng: \(suggestion) (chưa tự điền; đúng thì anh gõ vào ô Tiệm ở trên).")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    if let address = draft.result.vendorAddress {
                        LabeledContent("Địa chỉ đọc được", value: address)
                    }
                    if let phone = draft.result.vendorPhone {
                        LabeledContent("Điện thoại đọc được", value: phone)
                    }
                    if let store = draft.result.storeNumber {
                        LabeledContent("Mã cửa hàng", value: store)
                    }
                    if let last4 = draft.result.cardLast4 {
                        LabeledContent("Thẻ đọc được", value: "\(draft.result.cardBrand ?? "Thẻ") •• \(last4)")
                    } else {
                        LabeledContent("Thẻ đọc được", value: "Không thấy dòng thẻ")
                    }
                }

                Section("Phân loại — gợi ý theo thẻ, anh đổi được") {
                    if !reasonText.isEmpty {
                        Text(reasonText)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Picker("Loại", selection: $selectedKind) {
                        Text("CÁ NHÂN").tag(Classification.personal)
                        Text("BUSINESS").tag(Classification.business)
                        Text("CHƯA RÕ").tag(Classification.unknown)
                    }
                    .pickerStyle(.segmented)
                    Picker("Mục", selection: $selectedCategory) {
                        ForEach(categoryOptions, id: \.self) { option in
                            Label(option, systemImage: Categories.icon(for: option)).tag(option)
                        }
                    }
                    if selectedKind == .business {
                        TextField("Mục đích business (mua để làm gì)", text: $purposeText, axis: .vertical)
                    }
                    TextField("Ghi chú (tuỳ chọn)", text: $noteText, axis: .vertical)
                }

                if !draft.result.items.isEmpty {
                    Section("Từng món đọc được (\(draft.result.items.count))") {
                        ForEach(Array(draft.result.items.enumerated()), id: \.offset) { _, item in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name).font(.callout)
                                    Text("SL \(item.qty)" + (item.taxFlag.map { " · cờ \($0)" } ?? ""))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(formatMoney(optionalCents: item.amountCents))
                                    .font(.callout)
                                    .monospacedDigit()
                            }
                        }
                    }
                }

            }
            // v0.2: nút Lưu LUÔN nằm ở đáy màn (không phải cuộn hết danh
            // sách món mới thấy), kèm tổng + loại đang chọn để liếc lại.
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 6) {
                    HStack {
                        ClassificationBadge(kind: selectedKind)
                        Spacer()
                        Text(dollarsTextToCents(totalText).map { formatMoney(cents: $0) } ?? "Chưa có tổng")
                            .font(.headline)
                            .monospacedDigit()
                    }
                    Button { attemptSave() } label: {
                        Label(remainingInQueue > 0 ? "Lưu & sang tờ tiếp" : "Lưu hoá đơn",
                              systemImage: "checkmark.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                }
                .padding(.horizontal)
                .padding(.top, 10)
                .padding(.bottom, 6)
                .background(.bar)
            }
            .navigationTitle("Kiểm Lại Hoá Đơn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { showDiscardConfirm = true }
                }
            }
            .onAppear { applySuggestionOnce() }
            .alert("Có vẻ hoá đơn này đã có trong sổ", isPresented: $showDuplicateAlert) {
                Button("Vẫn lưu thêm") { save(ignoreDuplicate: true) }
                Button("Huỷ, không lưu", role: .cancel) {}
            } message: {
                if duplicateByKey {
                    Text("Mã chống trùng của tờ này khớp \(duplicateCount) hoá đơn đã lưu (cùng mã TC#). Anh kiểm tra kẻo tính trùng 2 lần.")
                } else {
                    Text("Đã có \(duplicateCount) hoá đơn cùng ngày, cùng tổng tiền\(vendorText.isEmpty ? "" : " ở tiệm này"). Anh kiểm tra kẻo tính trùng 2 lần.")
                }
            }
            .confirmationDialog("Bỏ tờ này, không lưu?", isPresented: $showDiscardConfirm, titleVisibility: .visible) {
                Button("Bỏ tờ này và ảnh vừa chụp", role: .destructive) { discardDraft() }
                Button("Quay lại kiểm tiếp", role: .cancel) {}
            } message: {
                Text("Ảnh/file vừa nạp của tờ này sẽ bị xoá khỏi máy vì chưa thuộc hoá đơn nào.")
            }
        }
    }

    private func moneyField(_ binding: Binding<String>) -> some View {
        TextField("0.00", text: binding)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .frame(width: 110)
    }

    private func applySuggestionOnce() {
        guard !suggestionApplied else { return }
        suggestionApplied = true
        let suggestion = suggestClassification(cardLast4: draft.result.cardLast4,
                                               cardBrand: draft.result.cardBrand,
                                               tails: cardTails)
        selectedKind = suggestion.0
        reasonText = suggestion.1
        if !Categories.list(for: selectedKind).contains(selectedCategory) {
            selectedCategory = Categories.defaultValue(for: selectedKind)
        }
        checkDuplicate()
    }

    private func checkDuplicate() {
        // Lọc trong bộ nhớ thay cho #Predicate so sánh String? — loại bỏ điểm
        // rủi ro biên dịch với macro predicate trên cột optional (đã xử lý khi duyệt).
        let all = (try? modelContext.fetch(FetchDescriptor<Receipt>())) ?? []
        if let key = draft.result.dedupeKey {
            duplicateByKey = true
            duplicateCount = all.filter { $0.dedupeKey == key }.count
            return
        }
        // v0.2: tiệm không có mã giao dịch -> trùng khi CÙNG NGÀY + CÙNG
        // TỔNG (+ cùng tên tiệm nếu đã có). Chỉ cảnh báo, anh quyết.
        duplicateByKey = false
        guard let total = dollarsTextToCents(totalText) else { duplicateCount = 0; return }
        let calendar = Calendar.current
        let vendor = vendorText.trimmingCharacters(in: .whitespaces)
        duplicateCount = all.filter { r in
            r.totalCents == total
                && calendar.isDate(r.date, inSameDayAs: dateValue)
                && (vendor.isEmpty || r.vendor.isEmpty || textMatches(r.vendor, vendor) || textMatches(vendor, r.vendor))
        }.count
    }

    /// v0.2: huỷ tờ đang kiểm -> xoá các file vừa lưu cho nó (chưa thuộc
    /// hoá đơn nào; để lại sẽ thành file mồ côi chiếm dung lượng).
    private func discardDraft() {
        var names = draft.originalFileNames
        if !draft.imageFileName.isEmpty && !names.contains(draft.imageFileName) {
            names.append(draft.imageFileName)
        }
        for name in names { ImageStore.delete(fileName: name) }
        onDone()
    }

    private func attemptSave() {
        checkDuplicate()
        if duplicateCount > 0 {
            showDuplicateAlert = true
        } else {
            save(ignoreDuplicate: false)
        }
    }

    private func save(ignoreDuplicate: Bool) {
        let receipt = Receipt()
        receipt.vendor = vendorText.trimmingCharacters(in: .whitespaces)
        receipt.date = dateValue
        receipt.subtotalCents = dollarsTextToCents(subtotalText)
        receipt.taxCents = dollarsTextToCents(taxText)
        receipt.totalCents = dollarsTextToCents(totalText)
        receipt.cardLast4 = draft.result.cardLast4
        receipt.cardBrand = draft.result.cardBrand
        receipt.classification = selectedKind
        receipt.classificationReason = reasonText
        receipt.category = selectedCategory
        receipt.businessPurpose = purposeText
        receipt.note = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        // v0.2: snapshot mã dòng Schedule C (E3) + hạn giữ 7 năm (F7).
        receipt.scheduleCLine = selectedKind == .business
            ? Categories.scheduleCLine(forCategory: selectedCategory)
            : nil
        receipt.retentionUntil = Receipt.retentionDate(forTaxYear: Calendar.current.component(.year, from: dateValue))
        receipt.dedupeKey = draft.result.dedupeKey
        receipt.vendorConfidence = draft.result.vendorConfidence
        receipt.dateConfidence = draft.result.dateConfidence
        receipt.totalConfidence = draft.result.totalConfidence
        receipt.imageFileName = draft.imageFileName
        receipt.ocrRawText = draft.result.rawText
        // --- WP2 bước 2: nối dây các trường mới (WP2-GATE, việc còn lại #1) ---
        receipt.stableID = UUID().uuidString
        receipt.sourceType = draft.sourceType
        // Có đuôi thẻ đọc được -> trả bằng thẻ; không có -> .unknown.
        // TUYỆT ĐỐI không đoán .cash: "không thấy dòng thẻ" khác hẳn "trả tiền mặt".
        receipt.paymentMethod = (draft.result.cardLast4?.isEmpty == false) ? .card : .unknown
        // Mã giao dịch tách khỏi khoá chống trùng: dedupeKey dạng "SAMS-TC-<số>"
        // hoặc "TC-<số>" thì phần số chính là transactionRef; khoá yếu dạng
        // "GEN|..." không chứa mã giao dịch -> để nil, không bịa.
        if let key = draft.result.dedupeKey {
            if key.hasPrefix("SAMS-TC-") {
                receipt.transactionRef = String(key.dropFirst("SAMS-TC-".count))
            } else if key.hasPrefix("TC-") {
                receipt.transactionRef = String(key.dropFirst("TC-".count))
            }
        }
        receipt.parserVersion = currentParserVersion
        // --- WP3: nối dây nguồn nạp file ---
        // Tên file gốc anh đã chọn (chỉ đường Files mới có) + danh sách file
        // bằng chứng gốc: PDF nạp vào giữ file PDF nguyên byte trong
        // ReceiptImages và tên của nó nằm ở đây (kèm imageFileName khi lớp
        // chữ đọc thẳng). Đường camera/Photos: cả hai để trống/nil như cũ.
        receipt.sourceFileName = draft.sourceFileName
        receipt.originalImageFileNames = draft.originalFileNames
        receipt.rawTextFromPDFTextLayer = draft.rawTextIsPDFTextLayer
        // --- WP5 bước 3: nối dây hạ cánh tiệm (WP5-SPEC mục 4) ---
        // Địa chỉ/điện thoại/mã cửa hàng là bằng chứng TRÍCH NGUYÊN VĂN từ
        // giấy (extractVendorContact ở Parser) — lưu đúng như đọc được,
        // không suy từ tên tiệm anh sửa tay ở ô "Tiệm / Vendor" phía trên:
        // anh đổi tên tiệm thì địa chỉ trên giấy vẫn là địa chỉ trên giấy.
        // Model WP2: vendorAddress là String (mặc định "") nên nil của
        // ParseResult hạ cánh thành ""; hai trường còn lại optional khớp.
        receipt.vendorAddress = draft.result.vendorAddress ?? ""
        receipt.vendorPhone = draft.result.vendorPhone
        receipt.storeNumber = draft.result.storeNumber
        // Dòng thuế riêng: CHỈ lưu khi tổng thuế anh đã duyệt ở màn Kiểm Lại còn
        // khớp Σ dòng thuế máy đọc. Anh sửa lệch đi thì giữ tổng gộp (taxCents
        // ở trên) và KHÔNG lưu chi tiết dòng — lưu chi tiết cũ cạnh tổng mới sẽ
        // bịa ra cơ cấu thuế không còn đúng với số anh đã chốt.
        let persistTaxLines = !draft.result.taxes.isEmpty
            && dollarsTextToCents(taxText) == draft.result.taxTotalCents
        if persistTaxLines {
            // Đồng bộ ngược chân tương thích cho màn cũ: taxCents = Σ taxLines
            // (bằng đúng số anh đã duyệt theo điều kiện ở trên).
            receipt.taxCents = draft.result.taxTotalCents
        }
        // Kỷ luật Hộp Chờ: còn cảnh báo / chưa rõ loại / business thiếu mục đích
        // -> ở trạng thái chờ duyệt, chưa phải chứng từ chính thức.
        let stillNeedsReview = selectedKind == .unknown
            || receipt.totalCents == nil
            || !draft.result.warnings.isEmpty
            || (selectedKind == .business && purposeText.trimmingCharacters(in: .whitespaces).isEmpty)
        receipt.status = stillNeedsReview ? .needsReview : .reviewed
        if !stillNeedsReview { receipt.reviewedAt = Date() }
        // F5: ghi nhận ô anh sửa tay so với số máy đọc.
        var userFields: [String] = []
        if receipt.vendor != (draft.result.vendor ?? "") { userFields.append("vendor") }
        if receipt.subtotalCents != draft.result.subtotalCents { userFields.append("subtotal") }
        if receipt.totalCents != draft.result.totalCents { userFields.append("total") }
        if !draft.result.taxes.isEmpty, receipt.taxCents != draft.result.taxTotalCents { userFields.append("tax") }
        receipt.userEnteredFieldNames = userFields

        modelContext.insert(receipt)
        for (index, parsed) in draft.result.items.enumerated() {
            let item = LineItem()
            item.name = parsed.name
            item.qty = parsed.qty
            item.unitPriceCents = parsed.unitPriceCents
            item.amountCents = parsed.amountCents
            item.taxFlag = parsed.taxFlag
            item.itemCode = parsed.itemCode
            item.sortIndex = index
            item.receipt = receipt
            modelContext.insert(item)
        }
        // WP2 bước 2: ghi các dòng thuế riêng (TaxLine) cùng quan hệ cascade
        // như LineItem — chỉ khi persistTaxLines đã chốt ở trên.
        if persistTaxLines {
            for (index, parsedTax) in draft.result.taxes.enumerated() {
                let line = TaxLine()
                line.label = parsedTax.label
                line.rateText = parsedTax.rateText
                line.amountCents = parsedTax.amountCents
                line.sortIndex = index
                line.receipt = receipt
                modelContext.insert(line)
            }
        }
        try? modelContext.save()
        onDone()
    }
}
