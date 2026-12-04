import SwiftUI
import SwiftData
import UIKit
import PDFKit
import ImageIO

// MARK: - Phân loại Cá nhân / Business / Chưa rõ

/// Phân loại của hoá đơn và của thẻ. Lưu trong SwiftData dưới dạng rawValue (String)
/// để tránh phụ thuộc vào kiểu enum trong tầng lưu trữ.
enum Classification: String, CaseIterable {
    case personal
    case business
    case unknown

    var label: String {
        switch self {
        case .personal: return "CÁ NHÂN"
        case .business: return "BUSINESS"
        case .unknown:  return "CHƯA RÕ"
        }
    }

    var iconName: String {
        switch self {
        case .personal: return "person.fill"
        case .business: return "briefcase.fill"
        case .unknown:  return "questionmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .personal: return Theme.personalColor
        case .business: return Theme.businessColor
        case .unknown:  return Color.gray
        }
    }
}

// MARK: - Màu theo DESIGN-V2 (4 tín hiệu: màu + icon + chữ + badge đuôi thẻ)

enum Theme {
    /// Cá nhân — xanh dương #005EB8
    static let personalColor = Color(red: 0.0, green: 94.0 / 255.0, blue: 184.0 / 255.0)
    /// Business — cam đất #9A4A00
    static let businessColor = Color(red: 154.0 / 255.0, green: 74.0 / 255.0, blue: 0.0)
}

// MARK: - Danh mục khởi điểm (BLUEPRINT mục 5 — bám Schedule C cho business)

enum Categories {
    static let business: [String] = [
        "Vật Tư (Supplies)",
        "Hàng Hoá/Giá Vốn (Inventory/COGS)",
        "Thiết Bị (Equipment)",
        "Ăn Uống (Meals)",
        "Đi Lại (Travel)",
        "Xe & Xăng (Vehicle/Fuel)",
        "Văn Phòng (Office)",
        "Phần Mềm (Software)",
        "Điện Nước/Internet (Utilities)",
        "Khác (Other)"
    ]
    static let personal: [String] = [
        "Đi Chợ",
        "Nhà Cửa",
        "Y Tế",
        "Khác"
    ]
    static func list(for kind: Classification) -> [String] {
        switch kind {
        case .business: return business
        case .personal: return personal
        case .unknown:  return business + personal
        }
    }
    /// v0.2: icon SF Symbols cho từng mục — nhìn là nhận ra, không phải đọc.
    static func icon(for category: String) -> String {
        switch category {
        case "Vật Tư (Supplies)": return "shippingbox.fill"
        case "Hàng Hoá/Giá Vốn (Inventory/COGS)": return "cart.fill"
        case "Thiết Bị (Equipment)": return "wrench.and.screwdriver.fill"
        case "Ăn Uống (Meals)": return "fork.knife"
        case "Đi Lại (Travel)": return "airplane"
        case "Xe & Xăng (Vehicle/Fuel)": return "fuelpump.fill"
        case "Văn Phòng (Office)": return "paperclip"
        case "Phần Mềm (Software)": return "laptopcomputer"
        case "Điện Nước/Internet (Utilities)": return "bolt.fill"
        case "Đi Chợ": return "basket.fill"
        case "Nhà Cửa": return "house.fill"
        case "Y Tế": return "cross.case.fill"
        default: return "tag.fill"
        }
    }

    static func defaultValue(for kind: Classification) -> String {
        switch kind {
        case .business: return "Khác (Other)"
        case .personal: return "Khác"
        case .unknown:  return "Khác (Other)"
        }
    }
}


// MARK: - WP2: Hình thức thanh toán (ACCOUNTING-SPEC D1)
// "unknown" là giá trị hợp lệ nhưng phải gắn cờ — phân biệt trả tiền mặt
// với "không đọc được thẻ", hai tình trạng bằng chứng hoàn toàn khác nhau.

enum PaymentMethod: String, CaseIterable {
    case card
    case cash
    case check
    case other
    case unknown
}

// MARK: - WP2: Nguồn nạp (ACCOUNTING-SPEC F3 — provenance)
// rawText của WP1 chỉ phân biệt được nhãn PDF khi nguồn nạp được lưu ở đây;
// WP3 (đường PDF) sẽ ghi .pdfImport khi nạp file.

enum SourceType: String, CaseIterable {
    case camera
    case photoLibrary
    case pdfImport
    case screenshot
    case unknown
    /// WP3: ảnh nạp từ app Files (không qua thư viện Photos) — tách khỏi
    /// .photoLibrary để dấu vết nguồn nạp trung thực. Thuần cộng thêm một
    /// case rawValue String mới: bản ghi cũ không đổi nghĩa, di trú nhẹ
    /// không bị ảnh hưởng (xem WP3-GATE.md).
    case fileImport
}

// MARK: - WP2: Cờ vốn hoá cho mục Thiết Bị (ACCOUNTING-SPEC E7)
// Thiết bị KHÔNG phải chi phí thường kỳ mặc định (§263(a)); app chỉ lưu
// trạng thái quyết định, việc chốt thuộc CPA của anh — xem WP2-GATE.md.

enum CapitalizationFlag: String, CaseIterable {
    case undecided
    case deMinimisExpense
    case depreciableAsset
}

// MARK: - WP2: Ánh xạ mục chi -> mã dòng Schedule C (ACCOUNTING-SPEC §3.2)
// Mã dòng lưu KÈM nhãn dưới dạng DỮ LIỆU SỬA ĐƯỢC (Master Plan §6: anh là
// LLC 1 thành viên -> Schedule C; hàng mua để dùng -> gợi ý Supplies).
// Bảng này chỉ là GỢI Ý MẶC ĐỊNH lúc xếp mục; mã đã lưu trên từng hoá đơn
// (Receipt.scheduleCLine) là snapshot và không bị bảng này ghi đè về sau.
// Dòng Phần Mềm ghi rõ unverified như ACCOUNTING-SPEC §3.2 đã ghi.

extension Categories {
    static func scheduleCLine(forCategory category: String) -> String? {
        switch category {
        case "Vật Tư (Supplies)": return "Sch C line 22"
        case "Hàng Hoá/Giá Vốn (Inventory/COGS)": return "Sch C Part III line 4 (COGS)"
        case "Thiết Bị (Equipment)": return "Form 4562 / Sch C line 13"
        case "Ăn Uống (Meals)": return "Sch C line 24b"
        case "Đi Lại (Travel)": return "Sch C line 24a"
        case "Xe & Xăng (Vehicle/Fuel)": return "Sch C line 9"
        case "Văn Phòng (Office)": return "Sch C line 18"
        case "Phần Mềm (Software)": return "Sch C line 18 or 27a (CPA unverified)"
        case "Điện Nước/Internet (Utilities)": return "Sch C line 25"
        case "Khác (Other)": return "Sch C line 27a"
        default: return nil
        }
    }
}

// MARK: - Trạng thái duyệt

enum ReceiptStatus: String {
    case needsReview
    case reviewed
}

// MARK: - Mô hình dữ liệu (SwiftData)
// Tiền lưu bằng CENT (Int) — chính xác tới từng cent, không dùng số thập phân lưu trữ.

@Model
final class Receipt {
    var vendor: String = ""
    var date: Date = Date()
    var subtotalCents: Int? = nil
    var taxCents: Int? = nil
    var totalCents: Int? = nil
    var cardLast4: String? = nil
    var cardBrand: String? = nil
    /// Classification.rawValue — phần phân loại RIÊNG của hoá đơn này (snapshot lúc xếp).
    /// Sửa thẻ về sau KHÔNG tự đổi giá trị này, trừ khi anh chọn "xếp lại hoá đơn cũ".
    var classificationRaw: String = Classification.unknown.rawValue
    /// Lý do gợi ý lúc phân loại, vd "Thẻ •• 2586 — đã đăng ký Business".
    var classificationReason: String = ""
    var category: String = ""
    /// Ghi chú mục đích business (sở thuế cần: mua để làm gì).
    var businessPurpose: String = ""
    /// Khoá chống trùng theo tiệm (Sam's = TC#). nil = chưa có khoá tin cậy.
    var dedupeKey: String? = nil
    /// Độ tin cậy OCR từng trường, 0.0–1.0 (0 = không có thông tin).
    var vendorConfidence: Double = 0
    var dateConfidence: Double = 0
    var totalConfidence: Double = 0
    /// Tên file ảnh gốc trong thư mục Documents/ReceiptImages của app.
    var imageFileName: String = ""
    var createdAt: Date = Date()
    /// ReceiptStatus.rawValue
    var statusRaw: String = ReceiptStatus.needsReview.rawValue
    /// Toàn văn OCR — phục vụ tìm kiếm full-text và kiểm tra lại khi cần.
    var ocrRawText: String = ""

    // MARK: WP2 — trường mới (ACCOUNTING-SPEC §5.2, theo thứ tự ưu tiên của
    // chuyên gia Kế toán). MỌI trường đều có giá trị mặc định hoặc optional
    // để kho Build 1 di trú nhẹ (lightweight) — xem WP2-GATE.md. Không
    // trường Build 1 nào bị xoá/đổi: taxCents và imageFileName GIỮ NGUYÊN
    // làm chân tương thích cho code hiện tại (ReceiptViews/HomeView).
    /// C3: các dòng thuế riêng (TAX 1 / TAX 2 / SALES TAX) — quan hệ ở dưới.
    /// C5: tiền tip nhà hàng, lưu RIÊNG — không bao giờ gộp vào total.
    var tipAmountCents: Int? = nil
    /// C6: tổng IN trên giấy khi cần phân biệt với số đã trả (total + tip).
    /// Build 1/2 chuyển tiếp: totalCents vẫn là tổng in; trường này chỉ
    /// được ghi khi bộ đọc cung cấp rõ, không tự suy ra.
    var totalPrintedCents: Int? = nil
    /// A2/A3: địa chỉ tiệm như in + điện thoại / mã cửa hàng.
    var vendorAddress: String = ""
    var vendorPhone: String? = nil
    var storeNumber: String? = nil
    /// A5/A6: mã giao dịch của tiệm + mã xác thực — trường riêng, tách khỏi
    /// dedupeKey (Build 1 nhét TC# chung vào dedupeKey).
    var transactionRef: String? = nil
    var authCode: String? = nil
    /// D1: hình thức thanh toán — PaymentMethod.rawValue.
    var paymentMethodRaw: String = PaymentMethod.unknown.rawValue
    /// F1/F2: danh sách MỌI ảnh gốc + ảnh phái sinh (tăng nét) lưu riêng.
    /// imageFileName (Build 1) vẫn là ảnh gốc đầu tiên; danh sách này là
    /// nguồn đầy đủ từ WP2 — helper allOriginalImageFileNames gộp cả hai.
    var originalImageFileNames: [String] = []
    var enhancedImageFileName: String? = nil
    /// E3: mã dòng Schedule C snapshot kèm mục chi (sửa được, xem trên).
    var scheduleCLine: String? = nil
    /// E5: ăn với ai / quan hệ business (chỉ bắt buộc khi mục Meals/Travel).
    var mealsAttendees: String = ""
    /// E7: cờ vốn hoá khi mục là Thiết Bị — CapitalizationFlag.rawValue.
    var capitalizationFlagRaw: String = CapitalizationFlag.undecided.rawValue
    /// E6: năm thuế anh sửa tay; nil = suy ra từ ngày mua (helper taxYear).
    var taxYearOverride: Int? = nil
    /// F3: nguồn nạp — SourceType.rawValue + tên file gốc nếu có.
    var sourceTypeRaw: String = SourceType.unknown.rawValue
    var sourceFileName: String? = nil
    /// WP3 bước 2 (F3 mục 3): true = ocrRawText trích thẳng từ lớp chữ
    /// PDF; false = chữ do OCR sinh ra (kể cả OCR trên ảnh render của
    /// PDF). Thuần cộng thêm, mặc định false: bản ghi cũ đọc là false —
    /// và chưa có bản ghi .pdfImport nào tồn tại trước WP3 nên không
    /// bản ghi cũ nào bị nhãn sai vì trường này.
    var rawTextFromPDFTextLayer: Bool = false
    /// F6: liên kết bản trùng — KHÔNG xoá bản trùng (điều cấm 3). stableID
    /// rỗng ở bản ghi cũ; bản ghi mới được cấp ở bước nối dây lưu (WP2 bước
    /// sau / WP6, nơi luật trùng được thực thi) — xem WP2-GATE.md.
    var stableID: String = ""
    var duplicateOfStableID: String? = nil
    var excludedFromTotals: Bool = false
    /// F5 (mức tối thiểu): thời điểm anh duyệt + tên các trường anh nhập
    /// tay (phân biệt số-máy-đọc với số-anh-nhập — hai giá trị chứng minh
    /// khác nhau theo Rev. Proc. 97-22).
    var reviewedAt: Date? = nil
    var userEnteredFieldNames: [String] = []
    /// F4: phiên bản bộ đọc đã sinh ra bản ghi này.
    var parserVersion: String = ""
    /// F7: hạn giữ = năm thuế + 7 năm. App KHÔNG bao giờ tự xoá theo hạn
    /// này (điều cấm 4) — trường chỉ để báo danh sách đến hạn sau này.
    var retentionUntil: Date? = nil
    /// V8: hoá đơn trả hàng/refund — tổng âm chỉ hợp lệ khi cờ này bật.
    var isReturn: Bool = false
    /// v0.2: ghi chú tự do của anh (tìm kiếm được, xuất ra CSV). Thuần
    /// cộng thêm, có mặc định -> di trú nhẹ, bản ghi cũ đọc là "".
    var note: String = ""

    @Relationship(deleteRule: .cascade, inverse: \LineItem.receipt)
    var items: [LineItem] = []

    /// WP2/C3: danh sách dòng thuế riêng của hoá đơn này.
    @Relationship(deleteRule: .cascade, inverse: \TaxLine.receipt)
    var taxLines: [TaxLine] = []

    init() {}

    var classification: Classification {
        get { Classification(rawValue: classificationRaw) ?? .unknown }
        set { classificationRaw = newValue.rawValue }
    }
    var status: ReceiptStatus {
        get { ReceiptStatus(rawValue: statusRaw) ?? .needsReview }
        set { statusRaw = newValue.rawValue }
    }

    // MARK: WP2 — helper tính từ trường mới (computed, không lưu trữ)

    var paymentMethod: PaymentMethod {
        get { PaymentMethod(rawValue: paymentMethodRaw) ?? .unknown }
        set { paymentMethodRaw = newValue.rawValue }
    }
    var sourceType: SourceType {
        get { SourceType(rawValue: sourceTypeRaw) ?? .unknown }
        set { sourceTypeRaw = newValue.rawValue }
    }
    var capitalizationFlag: CapitalizationFlag {
        get { CapitalizationFlag(rawValue: capitalizationFlagRaw) ?? .undecided }
        set { capitalizationFlagRaw = newValue.rawValue }
    }
    /// C4: tổng thuế. Ưu tiên Σ taxLines khi có dòng thuế riêng; chưa có
    /// thì dùng taxCents của Build 1. nil (chưa đọc được) và 0 (miễn thuế
    /// thật) giữ NGUYÊN hai nghĩa khác nhau — không bao giờ gộp.
    var taxTotalCents: Int? {
        if !taxLines.isEmpty {
            return taxLines.reduce(0) { $0 + $1.amountCents }
        }
        return taxCents
    }
    /// C5/C6: số đã trả thực tế = tổng in + tip. nil khi chưa có tổng in.
    var amountPaidCents: Int? {
        guard let printed = totalPrintedCents ?? totalCents else { return nil }
        return printed + (tipAmountCents ?? 0)
    }
    /// F1: mọi ảnh gốc — gộp imageFileName (Build 1) + danh sách WP2,
    /// giữ thứ tự, bỏ trùng và bỏ chuỗi rỗng.
    var allOriginalImageFileNames: [String] {
        var seen = Set<String>()
        var out: [String] = []
        for name in [imageFileName] + originalImageFileNames {
            if !name.isEmpty && seen.insert(name).inserted { out.append(name) }
        }
        return out
    }
    /// E6: năm thuế hiệu lực (anh sửa tay thắng suy ra từ ngày mua).
    var taxYear: Int {
        taxYearOverride ?? Calendar.current.component(.year, from: date)
    }

    // MARK: v0.2 — helper lưu trữ / tổng

    /// Mọi file bằng chứng của tờ (ảnh gốc + PDF gốc + ảnh tăng nét).
    var evidenceFileNames: [String] {
        var names = allOriginalImageFileNames
        if let enhanced = enhancedImageFileName, !enhanced.isEmpty, !names.contains(enhanced) {
            names.append(enhanced)
        }
        return names
    }

    /// Số tiền dùng cho MỌI phép cộng tổng trong app: bản trùng / tờ anh
    /// đánh dấu "không tính vào tổng" (F6) trả 0 thay vì cộng hai lần.
    var totalForSums: Int {
        excludedFromTotals ? 0 : (totalCents ?? 0)
    }

    /// Mã dòng Schedule C: snapshot đã lưu thắng; chưa có thì gợi ý theo mục.
    var effectiveScheduleCLine: String? {
        if let line = scheduleCLine, !line.isEmpty { return line }
        guard classification == .business else { return nil }
        return Categories.scheduleCLine(forCategory: category)
    }

    /// F7: hạn giữ chuẩn = 31/12 của (năm thuế + 7). Chỉ để nhắc, không tự xoá.
    static func retentionDate(forTaxYear year: Int) -> Date? {
        Calendar.current.date(from: DateComponents(year: year + 7, month: 12, day: 31))
    }
}

@Model
final class LineItem {
    var name: String = ""
    var qty: Int = 1
    var unitPriceCents: Int? = nil
    var amountCents: Int? = nil
    /// Cờ thuế cuối dòng hoá đơn (Sam's: Y / T). Chỉ là dữ kiện in trên giấy, không tự suy thuế.
    var taxFlag: String? = nil
    var itemCode: String? = nil
    var sortIndex: Int = 0
    /// WP2/B7: phân loại + mục Ở CẤP DÒNG — nền của tính năng tách hoá
    /// đơn theo dòng. Mặc định .unknown / rỗng = chưa tách, hành vi cấp
    /// hoá đơn như Build 1 giữ nguyên.
    var classificationRaw: String = Classification.unknown.rawValue
    var category: String = ""
    var scheduleCLine: String? = nil
    var receipt: Receipt? = nil

    init() {}

    /// WP2/B7: Classification của riêng dòng này (snapshot cấp dòng).
    var classification: Classification {
        get { Classification(rawValue: classificationRaw) ?? .unknown }
        set { classificationRaw = newValue.rawValue }
    }
}

// MARK: - WP2: Dòng thuế riêng (ACCOUNTING-SPEC C3)
// Một dòng TAX như in trên giấy: nhãn nguyên văn + thuế suất nếu có in +
// số tiền. Mẫu 001/002 cần 2 dòng: TAX 1 8.517% $9.60 và TAX 2 4.017% $3.90.

@Model
final class TaxLine {
    var label: String = ""
    var rateText: String? = nil
    var amountCents: Int = 0
    var sortIndex: Int = 0
    var receipt: Receipt? = nil

    init() {}
}

@Model
final class CardTail {
    /// Đúng 4 chữ số cuối. Không bao giờ lưu số thẻ đầy đủ.
    var last4: String = ""
    var brand: String = ""
    /// Classification.rawValue — chỉ dùng .personal / .business.
    var kindRaw: String = Classification.unknown.rawValue
    /// Thẻ ngưng dùng: giữ lại để hoá đơn cũ vẫn tra đúng, không xoá.
    var archived: Bool = false
    var createdAt: Date = Date()

    init() {}

    var kind: Classification {
        get { Classification(rawValue: kindRaw) ?? .unknown }
        set { kindRaw = newValue.rawValue }
    }
}

// MARK: - Gợi ý phân loại theo đuôi thẻ (gợi ý MẠNH, không phải phán quyết)

/// Trả về (loại gợi ý, câu lý do hiện cho anh thấy kèm nút Đổi).
/// Thẻ đã ngưng (archived) vẫn được tra — hoá đơn sót của thẻ cũ vẫn xếp đúng.
func suggestClassification(cardLast4: String?, cardBrand: String?, tails: [CardTail]) -> (Classification, String) {
    guard let last4 = cardLast4, !last4.isEmpty else {
        return (.unknown, "Không đọc được đuôi thẻ (tiền mặt hoặc dòng thẻ bị mờ) — anh chọn giúp")
    }
    // Ưu tiên thẻ đang dùng; không có thì tới thẻ đã ngưng.
    let active = tails.first { $0.last4 == last4 && !$0.archived }
    let archived = tails.first { $0.last4 == last4 && $0.archived }
    if let card = active ?? archived {
        let suffix = card.archived ? " (thẻ đã ngưng dùng)" : ""
        return (card.kind, "Thẻ •• \(last4) — đã đăng ký \(card.kind.label)\(suffix)")
    }
    let brandText = (cardBrand?.isEmpty == false) ? "\(cardBrand!) " : ""
    return (.unknown, "Thẻ \(brandText)•• \(last4) chưa đăng ký — anh chọn giúp")
}

// MARK: - Định dạng tiền

/// TỐI ƯU (v0.2): NumberFormatter rất tốn để tạo — trước đây mỗi lần
/// hiện 1 số tiền (mỗi dòng danh sách, mỗi lần vẽ lại) lại tạo mới một cái.
/// Nay dùng chung một bộ định dạng (khởi tạo lười, an toàn luồng khi đọc).
private let sharedMoneyFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.currencyCode = "USD"
    formatter.locale = Locale(identifier: "en_US")
    return formatter
}()

/// 21680 -> "$216.80"
func formatMoney(cents: Int) -> String {
    sharedMoneyFormatter.string(from: NSNumber(value: Double(cents) / 100.0)) ?? "$0.00"
}

func formatMoney(optionalCents cents: Int?) -> String {
    guard let cents = cents else { return "—" }
    return formatMoney(cents: cents)
}

/// "216.80" -> 21680 ; "-12.50" -> -1250 ; "216,80" -> 21680 ; "1,216.80" -> 121680
/// không đọc được -> nil.
/// SỬA LỖI (v0.2):
/// (1) Số âm (hoá đơn trả hàng) trước đây tính sai: "-12.50" ra -1150.
/// (2) Bàn phím số của máy đặt vùng Việt Nam gõ dấu phẩy thập phân
///     ("216,80"); bản cũ xoá mọi dấu phẩy nên ra 21680 ĐÔ ($21,680.00).
///     Nay: có phẩy mà không có chấm, và sau dấu phẩy cuối chỉ 1–2 chữ số
///     -> phẩy là dấu thập phân; còn lại phẩy là dấu ngăn nghìn.
func dollarsTextToCents(_ text: String) -> Int? {
    var cleaned = text
        .replacingOccurrences(of: "$", with: "")
        .replacingOccurrences(of: " ", with: "")
        .trimmingCharacters(in: .whitespaces)
    guard !cleaned.isEmpty else { return nil }
    var negative = false
    if cleaned.hasPrefix("-") || cleaned.hasPrefix("−") {
        negative = true
        cleaned = String(cleaned.dropFirst())
    } else if cleaned.hasPrefix("(") && cleaned.hasSuffix(")") && cleaned.count > 2 {
        negative = true
        cleaned = String(cleaned.dropFirst().dropLast())
    }
    if cleaned.contains(","), !cleaned.contains("."),
       let lastComma = cleaned.lastIndex(of: ",") {
        let after = cleaned[cleaned.index(after: lastComma)...]
        if (1...2).contains(after.count) {
            cleaned.replaceSubrange(lastComma...lastComma, with: ".")
        }
    }
    cleaned = cleaned.replacingOccurrences(of: ",", with: "")
    guard !cleaned.isEmpty, cleaned.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) else { return nil }
    let parts = cleaned.split(separator: ".", omittingEmptySubsequences: false)
    let cents: Int
    if parts.count == 1, let dollars = Int(parts[0]) {
        cents = dollars * 100
    } else {
        guard parts.count == 2 else { return nil }
        let dollars = parts[0].isEmpty ? 0 : (Int(parts[0]) ?? -1)
        guard dollars >= 0 else { return nil }
        var frac = String(parts[1])
        if frac.isEmpty { frac = "00" }
        if frac.count == 1 { frac += "0" }
        if frac.count > 2 { frac = String(frac.prefix(2)) }
        guard let fracCents = Int(frac) else { return nil }
        cents = dollars * 100 + fracCents
    }
    return negative ? -cents : cents
}

/// 21680 -> "216.80" (để nạp vào ô sửa tiền)
func centsToDollarsText(_ cents: Int?) -> String {
    guard let cents = cents else { return "" }
    let sign = cents < 0 ? "-" : ""
    let absCents = abs(cents)
    return "\(sign)\(absCents / 100).\(String(format: "%02d", absCents % 100))"
}

// MARK: - Kho ảnh gốc (Documents/ReceiptImages — thư mục riêng của app)

/// Bằng chứng gốc lưu trong thư mục của app (hiện trong Files → Trên iPhone → Sổ Hóa Đơn
/// nhờ UIFileSharingEnabled). Cấm fileImporter CHỌN THƯ MỤC ngoài — trên máy anh
/// (iOS 27.2) đường đó tự huỷ im lặng khi chọn thư mục của chính app (Test 0 đã kiểm chứng).
/// WP3 dùng fileImporter CHỌN FILE (chế độ khác, xem ScanView) — vẫn cần bài kiểm
/// riêng trên máy anh ở mốc M1 như ghi ở WP3-GATE.md.
enum ImageStore {
    /// TỐI ƯU (v0.2): đường dẫn thư mục tính một lần (trước đây mỗi lần
    /// gọi đều hỏi FileManager + kiểm tồn tại). Thư mục được tạo lại ở
    /// các hàm GHI (ensureDirectory) phòng khi anh lỡ xoá nó trong Files.
    static let directory: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("ReceiptImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private static func ensureDirectory() {
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    static func url(for fileName: String) -> URL {
        directory.appendingPathComponent(fileName)
    }

    /// Kiểm nhanh file còn trên máy (không giải mã ảnh / render PDF).
    static func fileExists(_ fileName: String) -> Bool {
        guard !fileName.isEmpty else { return false }
        return FileManager.default.fileExists(atPath: url(for: fileName).path)
    }

    static func saveJPEG(_ image: UIImage, quality: CGFloat = 0.8) -> String? {
        guard let data = image.jpegData(compressionQuality: quality) else { return nil }
        ensureDirectory()
        let name = UUID().uuidString + ".jpg"
        do {
            try data.write(to: url(for: name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    /// WP3: lưu file gốc NGUYÊN BYTE (PDF) vào cùng thư mục bằng chứng.
    /// Trả tên file đã lưu (UUID + đuôi) hoặc nil khi ghi lỗi — nơi gọi phải
    /// báo lỗi thật cho anh, không giả vờ đã lưu (luật B-2).
    static func saveFile(data: Data, fileExtension ext: String) -> String? {
        ensureDirectory()
        let name = UUID().uuidString + "." + ext
        do {
            try data.write(to: url(for: name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func load(fileName: String) -> UIImage? {
        guard !fileName.isEmpty else { return nil }
        let fileURL = url(for: fileName)
        if fileName.lowercased().hasSuffix(".pdf") {
            // WP3 (CODE-AUDIT F1 mục 5): bằng chứng là PDF gốc — byte gốc giữ
            // nguyên trong thư mục, hiển thị bằng render trang 1 (PDFKit).
            guard let doc = PDFDocument(url: fileURL), let page = doc.page(at: 0) else { return nil }
            let bounds = page.bounds(for: .cropBox)
            guard bounds.width > 0, bounds.height > 0 else { return nil }
            let targetWidth: CGFloat = 1240
            let size = CGSize(width: targetWidth, height: targetWidth * bounds.height / bounds.width)
            return page.thumbnail(of: size, for: .cropBox)
        }
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return UIImage(data: data)
    }

    // MARK: Bộ nhớ đệm ảnh (v0.2)
    // Trước đây MỖI dòng danh sách đọc + giải mã nguyên ảnh gốc (vài MB,
    // PDF còn render lại) ở MỖI lần vẽ lại -> cuộn giật, tốn pin, tốn RAM.
    // Nay: ảnh nhỏ (thumbnail) giải mã bằng ImageIO ở kích thước cần
    // dùng, chạy nền, giữ trong NSCache (hệ thống tự dọn khi thiếu RAM).
    // Tên file là UUID không bao giờ ghi đè nên cache không bao giờ cũ.

    private static let thumbnailCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 400
        return cache
    }()

    private static let fullImageCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 8
        return cache
    }()

    private static func thumbnailKey(_ fileName: String, _ maxPixel: CGFloat) -> NSString {
        "\(fileName)#\(Int(maxPixel))" as NSString
    }

    static func cachedThumbnail(fileName: String, maxPixel: CGFloat) -> UIImage? {
        guard !fileName.isEmpty else { return nil }
        return thumbnailCache.object(forKey: thumbnailKey(fileName, maxPixel))
    }

    /// Ảnh nhỏ cạnh dài tối đa `maxPixel` điểm ảnh. Gọi được từ luồng nền.
    static func thumbnail(fileName: String, maxPixel: CGFloat) -> UIImage? {
        guard !fileName.isEmpty else { return nil }
        let key = thumbnailKey(fileName, maxPixel)
        if let hit = thumbnailCache.object(forKey: key) { return hit }
        let fileURL = url(for: fileName)
        var result: UIImage? = nil
        if fileName.lowercased().hasSuffix(".pdf") {
            if let doc = PDFDocument(url: fileURL), let page = doc.page(at: 0) {
                let bounds = page.bounds(for: .cropBox)
                if bounds.width > 0, bounds.height > 0 {
                    let scale = maxPixel / max(bounds.width, bounds.height)
                    let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
                    result = page.thumbnail(of: size, for: .cropBox)
                }
            }
        } else {
            let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
            if let source = CGImageSourceCreateWithURL(fileURL as CFURL, sourceOptions) {
                let thumbOptions = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixel
                ] as CFDictionary
                if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions) {
                    result = UIImage(cgImage: cgImage)
                }
            }
        }
        if let result {
            thumbnailCache.setObject(result, forKey: key)
        }
        return result
    }

    static func cachedFullImage(fileName: String) -> UIImage? {
        guard !fileName.isEmpty else { return nil }
        return fullImageCache.object(forKey: fileName as NSString)
    }

    /// Ảnh đầy đủ (màn Chi Tiết / phóng to) — có cache vài tấm gần nhất.
    /// Gọi được từ luồng nền.
    static func fullImage(fileName: String) -> UIImage? {
        if let hit = cachedFullImage(fileName: fileName) { return hit }
        guard let image = load(fileName: fileName) else { return nil }
        fullImageCache.setObject(image, forKey: fileName as NSString)
        return image
    }

    static func delete(fileName: String) {
        guard !fileName.isEmpty else { return }
        try? FileManager.default.removeItem(at: url(for: fileName))
        fullImageCache.removeObject(forKey: fileName as NSString)
    }

    /// Dung lượng (byte) một file trong kho bằng chứng; 0 nếu không có.
    static func fileSize(_ fileName: String) -> Int64 {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url(for: fileName).path),
              let size = attrs[.size] as? NSNumber else { return 0 }
        return size.int64Value
    }
}
