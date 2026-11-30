import SwiftUI
import SwiftData
import UIKit
import UniformTypeIdentifiers
import CryptoKit

// MARK: - P2-1/P2-2: Lớp DTO + JSON dùng CHUNG cho Drive sync
//
// File này CHỈ còn lớp dữ liệu dùng chung: các DTO
// (MirrorReceiptSnapshot / MirrorReceiptFile / MirrorManifest /
// MirrorOriginalRef) + cặp mã hoá MirrorJSON an toàn, do
// DriveSync (P2-2), DriveRestore (A1) và ExportViews dùng —
// định dạng file trên Drive PHẢI giữ nguyên từng byte:
//   <thư mục GL-Keeper trên Drive>/
//     manifest.json            (mục lục: id, hash, trạng thái)
//     receipts/<id>/receipt.json + original-1.jpg|pdf …
//     _deleted/<id>/…          (xoá = CHUYỂN vào đây, không biến mất)
//
// ENGINE GƯƠNG FILES (MirrorSettings / MirrorSync /
// MirrorWriter / MirrorFolderPickerPresenter + mục "Gương
// Files" ở Cài Đặt) đã bị GỠ theo lệnh anh ngày 2026-11-29
// ("Mục này ko có work thì bỏ nó đi") — tiền tố tên "Mirror"
// trong các DTO được giữ nguyên vì nó đã nằm trong định dạng
// file Drive đang chạy, đổi tên là đổi định dạng.
//
// Kỷ luật cứng của lớp này:
// - Kho SwiftData trên máy là GỐC; lớp đồng bộ là lớp PHỤ —
//   lỗi đồng bộ chỉ được GHI NHẬN vào trạng thái, không bao
//   giờ chặn hay làm hỏng luồng lưu hoá đơn.
// - Danh tính thư mục của tờ = stableID đã có sẵn (tờ đời cũ
//   chưa có stableID thì suy id xác định từ trường bất biến
//   — xem MirrorReceiptSnapshot.folderID).
// - JSON chỉ qua Codable + cặp encoder/decoder an toàn (luật
//   L-2026-11-16-24): snapshot chứa Double (độ tin cậy) nên
//   encoder gắn .convertToString — cấm JSONSerialization.

// MARK: DTO receipt.json

struct MirrorItemSnapshot: Codable {
    var name: String
    var qty: Int
    var unitPriceCents: Int?
    var amountCents: Int?
    var taxFlag: String?
    var itemCode: String?
    var sortIndex: Int
    var classificationRaw: String
    var category: String
    var scheduleCLine: String?
}

struct MirrorTaxLineSnapshot: Codable {
    var label: String
    var rateText: String?
    var amountCents: Int
    var sortIndex: Int
}

/// Một file bằng chứng trong thư mục gương của tờ: tên file
/// gương (original-N.<đuôi>) + tên file nguồn trong kho máy +
/// số byte thật lúc gương (nil + missing khi file nguồn đã mất
/// trên máy — ghi nhận trung thực, không bịa).
struct MirrorOriginalRef: Codable {
    var mirrorFileName: String
    var sourceFileName: String
    var byteCount: Int?
    var missing: Bool
}

/// Toàn bộ trường của một hoá đơn cho receipt.json (PHASE2-PLAN
/// §2.3: "toàn bộ trường đã duyệt + độ tin cậy"). Thuần giá trị
/// (Sendable theo từng trường) — dựng trên main actor từ bản ghi
/// SwiftData rồi giao cho tác vụ nền ghi đĩa.
struct MirrorReceiptSnapshot: Codable {
    var folderID: String
    var stableID: String
    var vendor: String
    var date: Date
    var createdAt: Date
    var subtotalCents: Int?
    /// taxCents chân tương thích Build 1 + taxTotalCents (C4:
    /// Σ taxLines khi có, không thì taxCents) — ghi cả hai để
    /// khôi phục về sau không phải suy lại luật ưu tiên.
    var taxCents: Int?
    var taxTotalCents: Int?
    var totalCents: Int?
    var totalPrintedCents: Int?
    var tipAmountCents: Int?
    var amountPaidCents: Int?
    var cardLast4: String?
    var cardBrand: String?
    var paymentMethodRaw: String
    var classificationRaw: String
    var classificationReason: String
    var category: String
    var scheduleCLine: String?
    var businessPurpose: String
    var mealsAttendees: String
    var capitalizationFlagRaw: String
    var taxYear: Int
    var taxYearOverride: Int?
    var vendorAddress: String
    var vendorPhone: String?
    var storeNumber: String?
    var transactionRef: String?
    var authCode: String?
    var dedupeKey: String?
    var duplicateOfStableID: String?
    var excludedFromTotals: Bool
    var confirmedWithFlag: Bool
    var isReturn: Bool
    var statusRaw: String
    var reviewedAt: Date?
    var userEnteredFieldNames: [String]
    var parserVersion: String
    var vendorConfidence: Double
    var dateConfidence: Double
    var totalConfidence: Double
    var sourceTypeRaw: String
    var sourceFileName: String?
    var rawTextFromPDFTextLayer: Bool
    var retentionUntil: Date?
    var ocrRawText: String
    var imageFileName: String
    /// Mọi ảnh gốc theo đúng thứ tự bằng chứng (helper
    /// allOriginalImageFileNames của model) — writer suy tên
    /// file gương original-N từ vị trí trong danh sách này.
    var sourceOriginalFileNames: [String]
    var enhancedImageFileName: String?
    var items: [MirrorItemSnapshot]
    var taxLines: [MirrorTaxLineSnapshot]

    /// Danh tính thư mục: stableID khi đã có. Tờ đời cũ
    /// (pre-WP2) stableID rỗng -> id suy XÁC ĐỊNH từ các trường
    /// gần như bất biến của chính tờ (mốc tạo + tiệm + tổng +
    /// tên ảnh chính lúc gương lần đầu). Nếu các trường đó bị
    /// sửa về sau, thư mục cũ thành thư mục mồ côi — lượt gương
    /// KHÔNG tự xoá thư mục lạ (luật an toàn ở đầu file), chỉ
    /// thư mục mới được tạo thêm; ghi nhận rõ giới hạn này ở
    /// P2-1-DIFF.md.
    static func folderID(for receipt: Receipt) -> String {
        if !receipt.stableID.isEmpty { return receipt.stableID }
        let seed = "\(receipt.createdAt.timeIntervalSince1970)"
            + "|\(receipt.vendor)|\(receipt.totalCents ?? -1)"
            + "|\(receipt.imageFileName)"
        let digest = SHA256.hash(data: Data(seed.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return "pre2-" + String(hex.prefix(16))
    }

    static func make(from receipt: Receipt) -> MirrorReceiptSnapshot {
        MirrorReceiptSnapshot(
            folderID: folderID(for: receipt),
            stableID: receipt.stableID,
            vendor: receipt.vendor,
            date: receipt.date,
            createdAt: receipt.createdAt,
            subtotalCents: receipt.subtotalCents,
            taxCents: receipt.taxCents,
            taxTotalCents: receipt.taxTotalCents,
            totalCents: receipt.totalCents,
            totalPrintedCents: receipt.totalPrintedCents,
            tipAmountCents: receipt.tipAmountCents,
            amountPaidCents: receipt.amountPaidCents,
            cardLast4: receipt.cardLast4,
            cardBrand: receipt.cardBrand,
            paymentMethodRaw: receipt.paymentMethodRaw,
            classificationRaw: receipt.classificationRaw,
            classificationReason: receipt.classificationReason,
            category: receipt.category,
            scheduleCLine: receipt.scheduleCLine,
            businessPurpose: receipt.businessPurpose,
            mealsAttendees: receipt.mealsAttendees,
            capitalizationFlagRaw: receipt.capitalizationFlagRaw,
            taxYear: receipt.taxYear,
            taxYearOverride: receipt.taxYearOverride,
            vendorAddress: receipt.vendorAddress,
            vendorPhone: receipt.vendorPhone,
            storeNumber: receipt.storeNumber,
            transactionRef: receipt.transactionRef,
            authCode: receipt.authCode,
            dedupeKey: receipt.dedupeKey,
            duplicateOfStableID: receipt.duplicateOfStableID,
            excludedFromTotals: receipt.excludedFromTotals,
            confirmedWithFlag: receipt.confirmedWithFlag,
            isReturn: receipt.isReturn,
            statusRaw: receipt.statusRaw,
            reviewedAt: receipt.reviewedAt,
            userEnteredFieldNames: receipt.userEnteredFieldNames,
            parserVersion: receipt.parserVersion,
            vendorConfidence: receipt.vendorConfidence,
            dateConfidence: receipt.dateConfidence,
            totalConfidence: receipt.totalConfidence,
            sourceTypeRaw: receipt.sourceTypeRaw,
            sourceFileName: receipt.sourceFileName,
            rawTextFromPDFTextLayer: receipt.rawTextFromPDFTextLayer,
            retentionUntil: receipt.retentionUntil,
            ocrRawText: receipt.ocrRawText,
            imageFileName: receipt.imageFileName,
            sourceOriginalFileNames: receipt.allOriginalImageFileNames,
            enhancedImageFileName: receipt.enhancedImageFileName,
            items: receipt.items
                .sorted { $0.sortIndex < $1.sortIndex }
                .map { item in
                    MirrorItemSnapshot(
                        name: item.name, qty: item.qty,
                        unitPriceCents: item.unitPriceCents,
                        amountCents: item.amountCents,
                        taxFlag: item.taxFlag, itemCode: item.itemCode,
                        sortIndex: item.sortIndex,
                        classificationRaw: item.classificationRaw,
                        category: item.category,
                        scheduleCLine: item.scheduleCLine)
                },
            taxLines: receipt.taxLines
                .sorted { $0.sortIndex < $1.sortIndex }
                .map { line in
                    MirrorTaxLineSnapshot(
                        label: line.label, rateText: line.rateText,
                        amountCents: line.amountCents,
                        sortIndex: line.sortIndex)
                })
    }

    /// Hash nội dung (SHA-256 của JSON mã hoá xác định) — lượt
    /// gương so hash này với manifest để bỏ qua tờ không đổi.
    /// mirroredAt KHÔNG nằm trong snapshot nên hash ổn định
    /// giữa các lượt khi tờ không đổi thật.
    func contentHash() -> String {
        guard let data = try? MirrorJSON.encoder().encode(self)
        else { return "" }
        return SHA256.hash(data: data)
            .map { String(format: "%02x", $0) }.joined()
    }
}

/// Phong bì receipt.json trên đĩa: snapshot + mốc gương + danh
/// sách file bằng chứng đã sao (số byte đo thật ở lượt ghi).
struct MirrorReceiptFile: Codable {
    var formatVersion: Int
    var mirroredAt: Date
    var receipt: MirrorReceiptSnapshot
    var originals: [MirrorOriginalRef]
    var enhanced: MirrorOriginalRef?
}

// MARK: Manifest (mục lục ở gốc thư mục gương)

struct MirrorManifestEntry: Codable {
    var id: String
    var stableID: String
    var vendor: String
    var date: Date
    var totalCents: Int?
    var contentHash: String
    var updatedAt: Date
    /// "active" | "deleted" — xoá là trạng thái có dấu vết,
    /// không phải biến mất khỏi mục lục (§2.1).
    var status: String
    var deletedAt: Date?
}

struct MirrorManifest: Codable {
    var formatVersion: Int = 1
    var updatedAt: Date
    var entries: [MirrorManifestEntry]
}

// MARK: JSON an toàn (luật L-2026-11-16-24)

enum MirrorJSON {
    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        encoder.nonConformingFloatEncodingStrategy = .convertToString(
            positiveInfinity: "+inf", negativeInfinity: "-inf",
            nan: "nan")
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(
            positiveInfinity: "+inf", negativeInfinity: "-inf",
            nan: "nan")
        return decoder
    }
}

