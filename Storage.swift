import SwiftUI
import SwiftData
import UIKit

// MARK: - v0.2 LƯU TRỮ: sao lưu / khôi phục / xuất cho accountant / dọn dẹp
//
// Vì sao cần: kho SwiftData nằm ở Library/Application Support — anh KHÔNG
// thấy được trong Files và không mang đi được. Ảnh gốc thì nằm ở
// Documents/ReceiptImages (thấy được). Bản sao lưu JSON ghi vào
// Documents/Backups nên dữ liệu + ảnh đều nằm trong thư mục anh nhìn
// thấy và đi theo bản sao lưu iPhone. Luật cũ giữ nguyên: KHÔNG CloudKit,
// KHÔNG tự xoá hoá đơn/ảnh của anh. Thứ duy nhất app tự dọn là bản sao
// lưu TỰ ĐỘNG cũ của chính nó (giữ 14 bản gần nhất).

// MARK: Định dạng file sao lưu (JSON, phiên bản 1)
// Mọi trường đều optional khi đọc -> file của bản app khác (cũ/mới hơn)
// vẫn đọc được, trường thiếu nhận giá trị mặc định.

struct BackupLineItem: Codable {
    var name: String?
    var qty: Int?
    var unitPriceCents: Int?
    var amountCents: Int?
    var taxFlag: String?
    var itemCode: String?
    var sortIndex: Int?
    var classificationRaw: String?
    var category: String?
    var scheduleCLine: String?
}

struct BackupTaxLine: Codable {
    var label: String?
    var rateText: String?
    var amountCents: Int?
    var sortIndex: Int?
}

struct BackupReceipt: Codable {
    var stableID: String?
    var vendor: String?
    var date: Date?
    var subtotalCents: Int?
    var taxCents: Int?
    var totalCents: Int?
    var tipAmountCents: Int?
    var totalPrintedCents: Int?
    var cardLast4: String?
    var cardBrand: String?
    var classificationRaw: String?
    var classificationReason: String?
    var category: String?
    var businessPurpose: String?
    var note: String?
    var dedupeKey: String?
    var vendorConfidence: Double?
    var dateConfidence: Double?
    var totalConfidence: Double?
    var imageFileName: String?
    var originalImageFileNames: [String]?
    var enhancedImageFileName: String?
    var createdAt: Date?
    var statusRaw: String?
    var ocrRawText: String?
    var vendorAddress: String?
    var vendorPhone: String?
    var storeNumber: String?
    var transactionRef: String?
    var authCode: String?
    var paymentMethodRaw: String?
    var scheduleCLine: String?
    var mealsAttendees: String?
    var capitalizationFlagRaw: String?
    var taxYearOverride: Int?
    var sourceTypeRaw: String?
    var sourceFileName: String?
    var rawTextFromPDFTextLayer: Bool?
    var duplicateOfStableID: String?
    var excludedFromTotals: Bool?
    var reviewedAt: Date?
    var userEnteredFieldNames: [String]?
    var parserVersion: String?
    var retentionUntil: Date?
    var isReturn: Bool?
    var items: [BackupLineItem]?
    var taxLines: [BackupTaxLine]?

    init(_ r: Receipt) {
        stableID = r.stableID
        vendor = r.vendor
        date = r.date
        subtotalCents = r.subtotalCents
        taxCents = r.taxCents
        totalCents = r.totalCents
        tipAmountCents = r.tipAmountCents
        totalPrintedCents = r.totalPrintedCents
        cardLast4 = r.cardLast4
        cardBrand = r.cardBrand
        classificationRaw = r.classificationRaw
        classificationReason = r.classificationReason
        category = r.category
        businessPurpose = r.businessPurpose
        note = r.note
        dedupeKey = r.dedupeKey
        vendorConfidence = r.vendorConfidence
        dateConfidence = r.dateConfidence
        totalConfidence = r.totalConfidence
        imageFileName = r.imageFileName
        originalImageFileNames = r.originalImageFileNames
        enhancedImageFileName = r.enhancedImageFileName
        createdAt = r.createdAt
        statusRaw = r.statusRaw
        ocrRawText = r.ocrRawText
        vendorAddress = r.vendorAddress
        vendorPhone = r.vendorPhone
        storeNumber = r.storeNumber
        transactionRef = r.transactionRef
        authCode = r.authCode
        paymentMethodRaw = r.paymentMethodRaw
        scheduleCLine = r.scheduleCLine
        mealsAttendees = r.mealsAttendees
        capitalizationFlagRaw = r.capitalizationFlagRaw
        taxYearOverride = r.taxYearOverride
        sourceTypeRaw = r.sourceTypeRaw
        sourceFileName = r.sourceFileName
        rawTextFromPDFTextLayer = r.rawTextFromPDFTextLayer
        duplicateOfStableID = r.duplicateOfStableID
        excludedFromTotals = r.excludedFromTotals
        reviewedAt = r.reviewedAt
        userEnteredFieldNames = r.userEnteredFieldNames
        parserVersion = r.parserVersion
        retentionUntil = r.retentionUntil
        isReturn = r.isReturn
        items = r.items.sorted { $0.sortIndex < $1.sortIndex }.map { item in
            BackupLineItem(name: item.name, qty: item.qty, unitPriceCents: item.unitPriceCents,
                           amountCents: item.amountCents, taxFlag: item.taxFlag, itemCode: item.itemCode,
                           sortIndex: item.sortIndex, classificationRaw: item.classificationRaw,
                           category: item.category, scheduleCLine: item.scheduleCLine)
        }
        taxLines = r.taxLines.sorted { $0.sortIndex < $1.sortIndex }.map { line in
            BackupTaxLine(label: line.label, rateText: line.rateText,
                          amountCents: line.amountCents, sortIndex: line.sortIndex)
        }
    }

    /// Mọi file bằng chứng (gộp như Receipt.evidenceFileNames).
    var evidenceFileNames: [String] {
        var names: [String] = []
        for name in [imageFileName ?? ""] + (originalImageFileNames ?? []) + [enhancedImageFileName ?? ""] {
            if !name.isEmpty && !names.contains(name) { names.append(name) }
        }
        return names
    }

    var classification: Classification {
        Classification(rawValue: classificationRaw ?? "") ?? .unknown
    }

    /// Tạo bản ghi SwiftData mới từ bản sao lưu (chưa insert).
    func makeReceipt(context: ModelContext) -> Receipt {
        let r = Receipt()
        r.stableID = (stableID?.isEmpty == false) ? stableID! : UUID().uuidString
        r.vendor = vendor ?? ""
        r.date = date ?? Date()
        r.subtotalCents = subtotalCents
        r.taxCents = taxCents
        r.totalCents = totalCents
        r.tipAmountCents = tipAmountCents
        r.totalPrintedCents = totalPrintedCents
        r.cardLast4 = cardLast4
        r.cardBrand = cardBrand
        r.classificationRaw = classificationRaw ?? Classification.unknown.rawValue
        r.classificationReason = classificationReason ?? ""
        r.category = category ?? ""
        r.businessPurpose = businessPurpose ?? ""
        r.note = note ?? ""
        r.dedupeKey = dedupeKey
        r.vendorConfidence = vendorConfidence ?? 0
        r.dateConfidence = dateConfidence ?? 0
        r.totalConfidence = totalConfidence ?? 0
        r.imageFileName = imageFileName ?? ""
        r.originalImageFileNames = originalImageFileNames ?? []
        r.enhancedImageFileName = enhancedImageFileName
        r.createdAt = createdAt ?? Date()
        r.statusRaw = statusRaw ?? ReceiptStatus.needsReview.rawValue
        r.ocrRawText = ocrRawText ?? ""
        r.vendorAddress = vendorAddress ?? ""
        r.vendorPhone = vendorPhone
        r.storeNumber = storeNumber
        r.transactionRef = transactionRef
        r.authCode = authCode
        r.paymentMethodRaw = paymentMethodRaw ?? PaymentMethod.unknown.rawValue
        r.scheduleCLine = scheduleCLine
        r.mealsAttendees = mealsAttendees ?? ""
        r.capitalizationFlagRaw = capitalizationFlagRaw ?? CapitalizationFlag.undecided.rawValue
        r.taxYearOverride = taxYearOverride
        r.sourceTypeRaw = sourceTypeRaw ?? SourceType.unknown.rawValue
        r.sourceFileName = sourceFileName
        r.rawTextFromPDFTextLayer = rawTextFromPDFTextLayer ?? false
        r.duplicateOfStableID = duplicateOfStableID
        r.excludedFromTotals = excludedFromTotals ?? false
        r.reviewedAt = reviewedAt
        r.userEnteredFieldNames = userEnteredFieldNames ?? []
        r.parserVersion = parserVersion ?? ""
        r.retentionUntil = retentionUntil
        r.isReturn = isReturn ?? false
        context.insert(r)
        for (index, dto) in (items ?? []).enumerated() {
            let item = LineItem()
            item.name = dto.name ?? ""
            item.qty = dto.qty ?? 1
            item.unitPriceCents = dto.unitPriceCents
            item.amountCents = dto.amountCents
            item.taxFlag = dto.taxFlag
            item.itemCode = dto.itemCode
            item.sortIndex = dto.sortIndex ?? index
            item.classificationRaw = dto.classificationRaw ?? Classification.unknown.rawValue
            item.category = dto.category ?? ""
            item.scheduleCLine = dto.scheduleCLine
            item.receipt = r
            context.insert(item)
        }
        for (index, dto) in (taxLines ?? []).enumerated() {
            let line = TaxLine()
            line.label = dto.label ?? ""
            line.rateText = dto.rateText
            line.amountCents = dto.amountCents ?? 0
            line.sortIndex = dto.sortIndex ?? index
            line.receipt = r
            context.insert(line)
        }
        return r
    }
}

struct BackupCard: Codable {
    var last4: String?
    var brand: String?
    var kindRaw: String?
    var archived: Bool?
    var createdAt: Date?
}

struct BackupFile: Codable {
    var formatVersion: Int?
    var app: String?
    var appVersion: String?
    var createdAt: Date?
    var receipts: [BackupReceipt]?
    var cards: [BackupCard]?
}

// MARK: - Định dạng ngày dùng chung cho tên file / CSV

enum ExportFormat {
    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static let stampFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        return f
    }()
    static let csvDateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    /// Bỏ dấu + ký tự lạ để làm tên file an toàn: "Sam's Club" -> "Sams-Club".
    static func safeName(_ text: String, maxLength: Int = 28) -> String {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "D")
        var out = ""
        var lastDash = false
        for ch in folded {
            if ch.isASCII && (ch.isLetter || ch.isNumber) {
                out.append(ch)
                lastDash = false
            } else if !lastDash && !out.isEmpty {
                out.append("-")
                lastDash = true
            }
        }
        while out.hasSuffix("-") { out.removeLast() }
        if out.isEmpty { out = "ChuaRoTiem" }
        return String(out.prefix(maxLength))
    }

    /// Tên file bằng chứng khi xuất cho accountant — đọc là biết tờ nào:
    /// 2026-03-14_Sams-Club_216.80_a1b2c3.jpg (trang 2+ thêm _p2, _p3…).
    static func exportFileName(for r: BackupReceipt, evidenceIndex: Int, originalName: String) -> String {
        let day = dayFormatter.string(from: r.date ?? Date())
        let vendor = safeName(r.vendor ?? "")
        let amount = r.totalCents.map { centsToDollarsText($0) } ?? "na"
        let idPart = String((r.stableID ?? UUID().uuidString).prefix(6))
        let page = evidenceIndex > 0 ? "_p\(evidenceIndex + 1)" : ""
        let ext = (originalName as NSString).pathExtension.isEmpty ? "jpg" : (originalName as NSString).pathExtension.lowercased()
        return "\(day)_\(vendor)_\(amount)_\(idPart)\(page).\(ext)"
    }
}

// MARK: - CSV (mở được bằng Excel / Numbers / Google Sheets)

enum CSVExporter {
    static func escape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") || field.contains("\r") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }

    static func money(_ cents: Int?) -> String {
        guard let cents else { return "" }
        return centsToDollarsText(cents)
    }

    static func csvString(for receipts: [BackupReceipt]) -> String {
        let header = [
            "Ngay", "Tiem", "Loai", "Muc", "Dong Schedule C", "Subtotal", "Thue", "Tip", "Tong",
            "Khong tinh vao tong", "Tra hang", "The", "Hinh thuc TT", "Muc dich business",
            "An voi ai", "Ghi chu", "Trang thai", "Nam thue", "Ma giao dich", "Dia chi tiem",
            "File anh goc (trong thu muc AnhGoc)", "Ma hoa don (stableID)"
        ]
        var lines: [String] = [header.map(escape).joined(separator: ",")]
        for r in receipts {
            let kind = r.classification
            let scheduleLine: String = {
                if let line = r.scheduleCLine, !line.isEmpty { return line }
                if kind == .business { return Categories.scheduleCLine(forCategory: r.category ?? "") ?? "" }
                return ""
            }()
            let tax: Int? = {
                if let lines = r.taxLines, !lines.isEmpty {
                    return lines.reduce(0) { $0 + ($1.amountCents ?? 0) }
                }
                return r.taxCents
            }()
            let status = (ReceiptStatus(rawValue: r.statusRaw ?? "") ?? .needsReview) == .reviewed ? "Da duyet" : "Cho duyet"
            let taxYear = r.taxYearOverride ?? Calendar.current.component(.year, from: r.date ?? Date())
            let files = r.evidenceFileNames.enumerated().map { index, name in
                ExportFormat.exportFileName(for: r, evidenceIndex: index, originalName: name)
            }.joined(separator: " | ")
            let card = (r.cardLast4?.isEmpty == false) ? "\(r.cardBrand ?? "") ••\(r.cardLast4!)".trimmingCharacters(in: .whitespaces) : ""
            let row: [String] = [
                ExportFormat.csvDateTimeFormatter.string(from: r.date ?? Date()),
                r.vendor ?? "",
                kind.label,
                r.category ?? "",
                scheduleLine,
                money(r.subtotalCents),
                money(tax),
                money(r.tipAmountCents),
                money(r.totalCents),
                (r.excludedFromTotals ?? false) ? "x" : "",
                (r.isReturn ?? false) ? "x" : "",
                card,
                r.paymentMethodRaw ?? "",
                r.businessPurpose ?? "",
                r.mealsAttendees ?? "",
                r.note ?? "",
                status,
                String(taxYear),
                r.transactionRef ?? "",
                r.vendorAddress ?? "",
                files,
                r.stableID ?? ""
            ]
            lines.append(row.map(escape).joined(separator: ","))
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    /// UTF-8 có BOM để Excel hiện đúng tiếng Việt.
    static func csvData(for receipts: [BackupReceipt]) -> Data {
        var data = Data([0xEF, 0xBB, 0xBF])
        data.append(csvString(for: receipts).data(using: .utf8) ?? Data())
        return data
    }

    /// Bảng tổng theo loại + mục (đọc nhanh cho accountant).
    static func summaryText(year: Int, receipts: [BackupReceipt]) -> String {
        var out = "SO HOA DON - TONG HOP NAM \(year)\n"
        out += "Tao luc: \(ExportFormat.csvDateTimeFormatter.string(from: Date())) - app \(ExportFormat.appVersion)\n\n"
        let counted = receipts.filter { !($0.excludedFromTotals ?? false) }
        for kind in [Classification.business, .personal, .unknown] {
            let group = counted.filter { $0.classification == kind }
            guard !group.isEmpty else { continue }
            let total = group.reduce(0) { $0 + ($1.totalCents ?? 0) }
            out += "== \(kind.label): \(formatMoney(cents: total)) (\(group.count) hoa don)\n"
            var byCategory: [String: (Int, Int)] = [:]
            for r in group {
                let key = (r.category ?? "").isEmpty ? "Khac" : r.category!
                let old = byCategory[key] ?? (0, 0)
                byCategory[key] = (old.0 + (r.totalCents ?? 0), old.1 + 1)
            }
            for (name, value) in byCategory.sorted(by: { $0.value.0 > $1.value.0 }) {
                let line = kind == .business ? (Categories.scheduleCLine(forCategory: name) ?? "") : ""
                out += "   \(name)\(line.isEmpty ? "" : " [\(line)]"): \(formatMoney(cents: value.0)) (\(value.1))\n"
            }
            out += "\n"
        }
        let pending = receipts.filter { ($0.statusRaw ?? "") != ReceiptStatus.reviewed.rawValue }.count
        let excluded = receipts.count - counted.count
        out += "Tong so to: \(receipts.count) - cho duyet: \(pending) - khong tinh vao tong: \(excluded)\n"
        out += "Luu y: so lieu do app doc + anh duyet; ban chot thue thuoc CPA.\n"
        return out
    }
}

// MARK: - Nén thư mục thành ZIP (API hệ thống, không thư viện ngoài)
// NSFileCoordinator với .forUploading tự nén thư mục thành .zip — cách
// chuẩn trên iOS, mở được bằng app Files (chạm vào file zip là giải nén).

enum ZipHelper {
    static func zipDirectory(_ directory: URL, zipName: String) throws -> URL {
        var coordinatorError: NSError?
        var copyError: Error?
        var output: URL?
        NSFileCoordinator().coordinate(readingItemAt: directory, options: [.forUploading], error: &coordinatorError) { zippedURL in
            let destination = ExportCenter.exportRoot.appendingPathComponent(zipName)
            do {
                try? FileManager.default.removeItem(at: destination)
                try FileManager.default.copyItem(at: zippedURL, to: destination)
                output = destination
            } catch {
                copyError = error
            }
        }
        if let coordinatorError { throw coordinatorError }
        if let copyError { throw copyError }
        guard let output else { throw CocoaError(.fileWriteUnknown) }
        return output
    }
}

// MARK: - Xuất file (CSV / Tax Pack / gói sao lưu trọn bộ)

enum ExportCenter {
    /// Thư mục tạm riêng cho file xuất — dọn sạch trước mỗi lần xuất mới
    /// (chỉ chứa bản sao để chia sẻ, không chứa dữ liệu gốc).
    static var exportRoot: URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("SoHoaDonExports", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func cleanExports() {
        try? FileManager.default.removeItem(at: exportRoot)
    }

    /// Chép 1 file bằng chứng sang thư mục xuất: ưu tiên hard link (tức
    /// thì, không tốn thêm dung lượng), không được thì chép thật.
    private static func linkOrCopy(_ source: URL, to destination: URL) {
        let fm = FileManager.default
        try? fm.removeItem(at: destination)
        do {
            try fm.linkItem(at: source, to: destination)
        } catch {
            try? fm.copyItem(at: source, to: destination)
        }
    }

    /// CSV một tập hoá đơn. Chạy được ở luồng nền (chỉ dùng DTO).
    static func writeCSV(_ receipts: [BackupReceipt], baseName: String) throws -> URL {
        let url = exportRoot.appendingPathComponent("\(baseName).csv")
        try CSVExporter.csvData(for: receipts).write(to: url, options: .atomic)
        return url
    }

    /// TAX PACK năm: CSV + bảng tổng + toàn bộ ảnh gốc (đặt tên dễ đọc)
    /// + JSON dữ liệu, nén thành 1 file ZIP gửi accountant.
    static func buildTaxPack(year: Int, receipts: [BackupReceipt]) throws -> URL {
        let fm = FileManager.default
        let staging = exportRoot.appendingPathComponent("staging-\(UUID().uuidString)", isDirectory: true)
        let pack = staging.appendingPathComponent("SoHoaDon-TaxPack-\(year)", isDirectory: true)
        let images = pack.appendingPathComponent("AnhGoc", isDirectory: true)
        try fm.createDirectory(at: images, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }

        try CSVExporter.csvData(for: receipts).write(to: pack.appendingPathComponent("HoaDon-\(year).csv"))
        try Data(CSVExporter.summaryText(year: year, receipts: receipts).utf8)
            .write(to: pack.appendingPathComponent("TongHop-\(year).txt"))
        var missing: [String] = []
        for r in receipts {
            for (index, name) in r.evidenceFileNames.enumerated() {
                let source = ImageStore.url(for: name)
                guard fm.fileExists(atPath: source.path) else {
                    missing.append("\(r.vendor ?? "?") \(ExportFormat.dayFormatter.string(from: r.date ?? Date())): \(name)")
                    continue
                }
                let target = images.appendingPathComponent(
                    ExportFormat.exportFileName(for: r, evidenceIndex: index, originalName: name))
                linkOrCopy(source, to: target)
            }
        }
        if !missing.isEmpty {
            try Data(("THIEU FILE ANH GOC:\n" + missing.joined(separator: "\n") + "\n").utf8)
                .write(to: pack.appendingPathComponent("THIEU-ANH-GOC.txt"))
        }
        let file = BackupFile(formatVersion: 1, app: "SoHoaDon", appVersion: ExportFormat.appVersion,
                              createdAt: Date(), receipts: receipts, cards: nil)
        try BackupManager.encoder.encode(file).write(to: pack.appendingPathComponent("du-lieu-\(year).json"))
        return try ZipHelper.zipDirectory(pack, zipName: "SoHoaDon-TaxPack-\(year).zip")
    }

    /// GÓI TRỌN BỘ: file sao lưu JSON + thư mục ReceiptImages nguyên tên.
    /// Giải nén trong Files rồi dùng "Khôi phục" chọn file JSON + các ảnh.
    static func buildFullArchive(backupURL: URL) throws -> URL {
        let fm = FileManager.default
        let stamp = ExportFormat.stampFormatter.string(from: Date())
        let staging = exportRoot.appendingPathComponent("staging-\(UUID().uuidString)", isDirectory: true)
        let pack = staging.appendingPathComponent("SoHoaDon-TronBo-\(stamp)", isDirectory: true)
        let images = pack.appendingPathComponent("ReceiptImages", isDirectory: true)
        try fm.createDirectory(at: images, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }
        linkOrCopy(backupURL, to: pack.appendingPathComponent(backupURL.lastPathComponent))
        let names = (try? fm.contentsOfDirectory(atPath: ImageStore.directory.path)) ?? []
        for name in names where !name.hasPrefix(".") {
            linkOrCopy(ImageStore.url(for: name), to: images.appendingPathComponent(name))
        }
        return try ZipHelper.zipDirectory(pack, zipName: "SoHoaDon-TronBo-\(stamp).zip")
    }
}

// MARK: - Sao lưu / khôi phục

struct BackupInfo: Identifiable, Hashable {
    var url: URL
    var date: Date
    var size: Int64
    var isAuto: Bool
    var id: String { url.lastPathComponent }
}

struct RestoreReport {
    var added = 0
    var skippedExisting = 0
    var cardsAdded = 0
    var imagesCopied = 0
    var missingImages = 0

    var summary: String {
        var parts = ["Thêm \(added) hoá đơn", "bỏ qua \(skippedExisting) tờ đã có"]
        if cardsAdded > 0 { parts.append("thêm \(cardsAdded) thẻ") }
        if imagesCopied > 0 { parts.append("chép \(imagesCopied) ảnh gốc") }
        var text = parts.joined(separator: ", ") + "."
        if missingImages > 0 {
            text += " Còn \(missingImages) file ảnh gốc chưa có trên máy — anh chọn lại file JSON cùng các ảnh trong thư mục ReceiptImages của gói sao lưu."
        }
        return text
    }
}

enum BackupError: LocalizedError {
    case noBackupFile
    case unreadable(String)

    var errorDescription: String? {
        switch self {
        case .noBackupFile: return "Chưa chọn file sao lưu .json nào."
        case .unreadable(let detail): return "File sao lưu không đọc được: \(detail)"
        }
    }
}

enum BackupManager {
    static let autoBackupEnabledKey = "autoBackupEnabled"
    static let lastAutoBackupKey = "lastAutoBackupAt"
    static let keepAutoBackups = 14

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    static var backupsDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var autoBackupEnabled: Bool {
        UserDefaults.standard.object(forKey: autoBackupEnabledKey) as? Bool ?? true
    }

    static func snapshot(context: ModelContext) -> BackupFile {
        let receipts = (try? context.fetch(FetchDescriptor<Receipt>(sortBy: [SortDescriptor(\.date)]))) ?? []
        let cards = (try? context.fetch(FetchDescriptor<CardTail>())) ?? []
        return BackupFile(
            formatVersion: 1,
            app: "SoHoaDon",
            appVersion: ExportFormat.appVersion,
            createdAt: Date(),
            receipts: receipts.map { BackupReceipt($0) },
            cards: cards.map { BackupCard(last4: $0.last4, brand: $0.brand, kindRaw: $0.kindRaw,
                                          archived: $0.archived, createdAt: $0.createdAt) }
        )
    }

    /// Ghi 1 bản sao lưu JSON vào Documents/Backups. Trả URL file.
    @discardableResult
    static func writeBackup(context: ModelContext, auto: Bool) throws -> URL {
        let file = snapshot(context: context)
        let data = try encoder.encode(file)
        let prefix = auto ? "auto-" : ""
        let name = "\(prefix)SoHoaDon-backup-\(ExportFormat.stampFormatter.string(from: Date())).json"
        let url = backupsDirectory.appendingPathComponent(name)
        try data.write(to: url, options: .atomic)
        if auto { pruneAutoBackups() }
        return url
    }

    /// Sao lưu tự động tối đa 1 lần/20 giờ. Kho trống thì KHÔNG ghi (để
    /// một lần mở lỗi/kho rỗng không đẩy các bản tốt cũ ra khỏi vòng giữ).
    static func autoBackupIfNeeded(context: ModelContext) {
        guard autoBackupEnabled else { return }
        let defaults = UserDefaults.standard
        if let last = defaults.object(forKey: lastAutoBackupKey) as? Date,
           Date().timeIntervalSince(last) < 20 * 3600 {
            return
        }
        let count = (try? context.fetchCount(FetchDescriptor<Receipt>())) ?? 0
        guard count > 0 else { return }
        if (try? writeBackup(context: context, auto: true)) != nil {
            defaults.set(Date(), forKey: lastAutoBackupKey)
        }
    }

    static func listBackups() -> [BackupInfo] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
        let urls = (try? fm.contentsOfDirectory(at: backupsDirectory, includingPropertiesForKeys: keys)) ?? []
        return urls
            .filter { $0.pathExtension.lowercased() == "json" }
            .map { url in
                let values = try? url.resourceValues(forKeys: Set(keys))
                return BackupInfo(url: url,
                                  date: values?.contentModificationDate ?? .distantPast,
                                  size: Int64(values?.fileSize ?? 0),
                                  isAuto: url.lastPathComponent.hasPrefix("auto-"))
            }
            .sorted { $0.date > $1.date }
    }

    /// Chỉ dọn bản sao lưu TỰ ĐỘNG cũ của app (giữ 14 bản mới nhất).
    /// Bản anh bấm tay không bao giờ bị app xoá.
    static func pruneAutoBackups() {
        let autos = listBackups().filter { $0.isAuto }
        guard autos.count > keepAutoBackups else { return }
        for info in autos.dropFirst(keepAutoBackups) {
            try? FileManager.default.removeItem(at: info.url)
        }
    }

    /// Khôi phục: GỘP vào kho hiện tại, không bao giờ ghi đè/xoá tờ đang
    /// có. Tờ trùng stableID (hoặc trùng ngày tạo + tiệm + tổng với bản
    /// ghi đời cũ chưa có stableID) -> bỏ qua. Các file ảnh chọn kèm được
    /// chép vào kho bằng chứng nếu tờ nào đó cần mà máy chưa có.
    static func restore(from urls: [URL], context: ModelContext) throws -> RestoreReport {
        var report = RestoreReport()
        guard let jsonURL = urls.first(where: { $0.pathExtension.lowercased() == "json" }) else {
            throw BackupError.noBackupFile
        }
        let data: Data
        do {
            let scoped = jsonURL.startAccessingSecurityScopedResource()
            defer { if scoped { jsonURL.stopAccessingSecurityScopedResource() } }
            data = try Data(contentsOf: jsonURL)
        }
        let file: BackupFile
        do {
            file = try decoder.decode(BackupFile.self, from: data)
        } catch {
            throw BackupError.unreadable(error.localizedDescription)
        }

        let existing = (try? context.fetch(FetchDescriptor<Receipt>())) ?? []
        var knownIDs = Set(existing.map(\.stableID).filter { !$0.isEmpty })
        let legacyKeys = Set(existing.map { legacyKey(createdAt: $0.createdAt, vendor: $0.vendor, total: $0.totalCents) })

        var neededImages = Set<String>()
        for dto in file.receipts ?? [] {
            if let id = dto.stableID, !id.isEmpty, knownIDs.contains(id) {
                report.skippedExisting += 1
                continue
            }
            if legacyKeys.contains(legacyKey(createdAt: dto.createdAt ?? .distantPast, vendor: dto.vendor ?? "", total: dto.totalCents)) {
                report.skippedExisting += 1
                continue
            }
            let receipt = dto.makeReceipt(context: context)
            knownIDs.insert(receipt.stableID)
            report.added += 1
            for name in dto.evidenceFileNames where !ImageStore.fileExists(name) {
                neededImages.insert(name)
            }
        }

        let cards = (try? context.fetch(FetchDescriptor<CardTail>())) ?? []
        let cardTails = Set(cards.map(\.last4))
        for dto in file.cards ?? [] {
            guard let last4 = dto.last4, !last4.isEmpty, !cardTails.contains(last4) else { continue }
            let card = CardTail()
            card.last4 = last4
            card.brand = dto.brand ?? ""
            card.kindRaw = dto.kindRaw ?? Classification.unknown.rawValue
            card.archived = dto.archived ?? false
            card.createdAt = dto.createdAt ?? Date()
            context.insert(card)
            report.cardsAdded += 1
        }
        try context.save()

        // Ảnh chọn kèm: chỉ chép file mà một tờ đang thiếu, giữ NGUYÊN tên.
        for url in urls where url != jsonURL {
            let name = url.lastPathComponent
            guard neededImages.contains(name) else { continue }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            if let bytes = try? Data(contentsOf: url) {
                try? FileManager.default.createDirectory(at: ImageStore.directory, withIntermediateDirectories: true)
                if (try? bytes.write(to: ImageStore.url(for: name), options: .atomic)) != nil {
                    neededImages.remove(name)
                    report.imagesCopied += 1
                }
            }
        }
        report.missingImages = neededImages.count
        return report
    }

    private static func legacyKey(createdAt: Date, vendor: String, total: Int?) -> String {
        "\(Int(createdAt.timeIntervalSince1970))|\(vendor)|\(total.map(String.init) ?? "nil")"
    }
}

// MARK: - Bảo trì kho (chạy 1 lần khi mở app, nhẹ)

enum StorageMaintenance {
    /// Cấp stableID cho bản ghi đời cũ (cần cho khôi phục không trùng) và
    /// điền hạn giữ F7 còn trống. Không đổi bất kỳ số liệu nào.
    static func backfill(context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<Receipt>())) ?? []
        var changed = false
        for r in all {
            if r.stableID.isEmpty {
                r.stableID = UUID().uuidString
                changed = true
            }
            if r.retentionUntil == nil {
                r.retentionUntil = Receipt.retentionDate(forTaxYear: r.taxYear)
                changed = true
            }
        }
        if changed { try? context.save() }
    }
}

// MARK: - Xoá hoá đơn (dùng chung cho Chi Tiết + vuốt trong danh sách)

enum ReceiptStore {
    /// Xoá hẳn 1 hoá đơn + MỌI file bằng chứng của nó (bản cũ chỉ xoá
    /// imageFileName, để sót PDF gốc / bản quét lại thành file mồ côi).
    static func delete(_ receipt: Receipt, context: ModelContext) {
        for name in receipt.evidenceFileNames {
            ImageStore.delete(fileName: name)
        }
        context.delete(receipt)
        try? context.save()
    }
}

// MARK: - Thống kê dung lượng + file mồ côi

struct StorageStats {
    var imageFileCount = 0
    var imageBytes: Int64 = 0
    var backupCount = 0
    var backupBytes: Int64 = 0
    /// File trong ReceiptImages không thuộc hoá đơn nào (vd quét xong bấm
    /// huỷ ở bản cũ) và đã cũ hơn 1 ngày.
    var orphanNames: [String] = []
    var orphanBytes: Int64 = 0

    static func compute(referenced: Set<String>) -> StorageStats {
        var stats = StorageStats()
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey]
        let files = (try? fm.contentsOfDirectory(at: ImageStore.directory, includingPropertiesForKeys: keys)) ?? []
        let cutoff = Date().addingTimeInterval(-24 * 3600)
        for url in files {
            let values = try? url.resourceValues(forKeys: Set(keys))
            if values?.isDirectory == true { continue }
            let size = Int64(values?.fileSize ?? 0)
            stats.imageFileCount += 1
            stats.imageBytes += size
            let name = url.lastPathComponent
            if !referenced.contains(name) && !name.hasPrefix("."),
               (values?.contentModificationDate ?? Date()) < cutoff {
                stats.orphanNames.append(name)
                stats.orphanBytes += size
            }
        }
        for info in BackupManager.listBackups() {
            stats.backupCount += 1
            stats.backupBytes += info.size
        }
        return stats
    }
}

func formatBytes(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}

// MARK: - Bảng chia sẻ hệ thống (AirDrop, Mail, Lưu vào Files…)

struct ExportItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ActivityView: UIViewControllerRepresentable {
    var items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Ảnh thu nhỏ tải nền (dòng danh sách)

struct ReceiptThumbnailView: View {
    var fileName: String
    var width: CGFloat = 44
    var height: CGFloat = 56
    @State private var image: UIImage?

    init(fileName: String, width: CGFloat = 44, height: CGFloat = 56) {
        self.fileName = fileName
        self.width = width
        self.height = height
        _image = State(initialValue: ImageStore.cachedThumbnail(fileName: fileName, maxPixel: Self.maxPixel(width, height)))
    }

    private static func maxPixel(_ w: CGFloat, _ h: CGFloat) -> CGFloat {
        max(w, h) * 3
    }

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.secondary.opacity(0.12))
                Image(systemName: "doc.text")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .task(id: fileName) {
            guard image == nil, !fileName.isEmpty else { return }
            let name = fileName
            let px = Self.maxPixel(width, height)
            let loaded = await Task.detached(priority: .utility) {
                ImageStore.thumbnail(fileName: name, maxPixel: px)
            }.value
            image = loaded
        }
    }
}

// MARK: - Ảnh bằng chứng đầy đủ (tải nền, chạm để phóng to)

struct EvidenceImageView: View {
    var fileName: String
    var maxHeight: CGFloat = 320
    @State private var image: UIImage?
    @State private var failed = false
    @State private var showViewer = false

    init(fileName: String, maxHeight: CGFloat = 320) {
        self.fileName = fileName
        self.maxHeight = maxHeight
        _image = State(initialValue: ImageStore.cachedFullImage(fileName: fileName))
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: maxHeight)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture { showViewer = true }
                    .accessibilityHint("Chạm để phóng to")
            } else if failed {
                Label("Không mở được file ảnh gốc", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .task(id: fileName) {
            guard image == nil else { return }
            let name = fileName
            let loaded = await Task.detached(priority: .userInitiated) {
                ImageStore.fullImage(fileName: name)
            }.value
            image = loaded
            failed = loaded == nil
        }
        .fullScreenCover(isPresented: $showViewer) {
            if let image {
                ZoomableImageViewer(image: image, shareURL: ImageStore.url(for: fileName))
            }
        }
    }
}

/// Ô nhỏ cho trang/bản bằng chứng phụ: chạm mở trình xem phóng to.
struct EvidencePageButton: View {
    var fileName: String
    var index: Int
    @State private var viewerImage: UIImage?
    @State private var showViewer = false

    var body: some View {
        Button {
            let name = fileName
            Task {
                let loaded = await Task.detached(priority: .userInitiated) {
                    ImageStore.fullImage(fileName: name)
                }.value
                viewerImage = loaded
                showViewer = loaded != nil
            }
        } label: {
            VStack(spacing: 4) {
                ReceiptThumbnailView(fileName: fileName, width: 72, height: 96)
                Text(fileName.lowercased().hasSuffix(".pdf") ? "PDF" : "Trang \(index + 1)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .fullScreenCover(isPresented: $showViewer) {
            if let viewerImage {
                ZoomableImageViewer(image: viewerImage, shareURL: ImageStore.url(for: fileName))
            }
        }
    }
}

struct ZoomableImageViewer: View {
    var image: UIImage
    var shareURL: URL? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZoomableScrollView(image: image)
                .ignoresSafeArea(edges: .bottom)
                .background(Color.black)
                .navigationTitle("Ảnh gốc")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Xong") { dismiss() }
                    }
                    if let shareURL {
                        ToolbarItem(placement: .primaryAction) {
                            ShareLink(item: shareURL) {
                                Image(systemName: "square.and.arrow.up")
                            }
                        }
                    }
                }
        }
    }
}

/// UIScrollView bọc cho SwiftUI: chụm 2 ngón để phóng to, chạm đúp để
/// phóng/thu — xem rõ từng chữ trên hoá đơn khi đối chiếu số.
struct ZoomableScrollView: UIViewRepresentable {
    var image: UIImage

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 6
        scroll.bouncesZoom = true
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        scroll.backgroundColor = .black
        scroll.delegate = context.coordinator
        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        imageView.frame = scroll.bounds
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scroll.addSubview(imageView)
        context.coordinator.imageView = imageView
        let doubleTap = UITapGestureRecognizer(target: context.coordinator,
                                               action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scroll.addGestureRecognizer(doubleTap)
        return scroll
    }

    func updateUIView(_ uiView: UIScrollView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var imageView: UIImageView?

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let scroll = gesture.view as? UIScrollView else { return }
            if scroll.zoomScale > scroll.minimumZoomScale {
                scroll.setZoomScale(scroll.minimumZoomScale, animated: true)
            } else {
                let point = gesture.location(in: imageView)
                let size = CGSize(width: scroll.bounds.width / 3, height: scroll.bounds.height / 3)
                scroll.zoom(to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2,
                                       width: size.width, height: size.height), animated: true)
            }
        }
    }
}
