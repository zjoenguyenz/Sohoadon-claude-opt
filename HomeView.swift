import SwiftUI
import SwiftData

/// Trang Chủ: thẻ Chờ Duyệt lên đầu (khi có việc), 2 ô tổng năm nay
/// Cá nhân / Business tách bạch, vài hoá đơn gần nhất. (DESIGN-V2 / Copilot Money)
struct HomeView: View {
    @Query(sort: \Receipt.date, order: .reverse) private var receipts: [Receipt]
    @Environment(AppRouter.self) private var router

    /// TỐI ƯU (v0.2): mọi con số của Trang Chủ tính trong MỘT lượt duyệt
    /// danh sách (bản cũ lọc lại cả kho 6–8 lần mỗi lần vẽ).
    private struct Stats {
        var year = 0
        var personal = 0
        var business = 0
        var unknown = 0
        var monthPersonal = 0
        var monthBusiness = 0
        var needsReview = 0
        var missingImage = 0
        var topCategories: [(name: String, kind: Classification, total: Int)] = []
    }

    private func computeStats() -> Stats {
        let calendar = Calendar.current
        let now = Date()
        var stats = Stats()
        stats.year = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: now)
        var categoryTotals: [String: (Classification, Int)] = [:]
        for receipt in receipts {
            if receipt.status == .needsReview { stats.needsReview += 1 }
            let comps = calendar.dateComponents([.year, .month], from: receipt.date)
            guard comps.year == stats.year else { continue }
            if !receiptHasOriginalImage(receipt) { stats.missingImage += 1 }
            let amount = receipt.totalForSums
            switch receipt.classification {
            case .personal: stats.personal += amount
            case .business: stats.business += amount
            case .unknown: stats.unknown += amount
            }
            if comps.month == month {
                if receipt.classification == .personal { stats.monthPersonal += amount }
                if receipt.classification == .business { stats.monthBusiness += amount }
            }
            let key = receipt.category.isEmpty ? "Khác" : receipt.category
            let old = categoryTotals[key] ?? (receipt.classification, 0)
            categoryTotals[key] = (old.0, old.1 + amount)
        }
        stats.topCategories = categoryTotals
            .map { (name: $0.key, kind: $0.value.0, total: $0.value.1) }
            .filter { $0.total != 0 }
            .sorted { $0.total > $1.total }
            .prefix(6)
            .map { $0 }
        return stats
    }

    var body: some View {
        let stats = computeStats()
        NavigationStack {
            List {
                // v0.2: hành động chính của app (chụp hoá đơn) ngay đầu
                // Trang Chủ — 1 chạm mở thẳng camera / thư viện / Files.
                Section {
                    HStack(spacing: 10) {
                        quickAction("Quét", "doc.viewfinder.fill", prominent: true) { router.startScan(.camera) }
                        quickAction("Ảnh", "photo.on.rectangle.angled") { router.startScan(.photos) }
                        quickAction("File", "folder.fill") { router.startScan(.files) }
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                    .listRowBackground(Color.clear)
                }

                if stats.needsReview > 0 {
                    Section {
                        NavigationLink {
                            ReceiptListView(onlyNeedsReview: true, embedInNavigation: false)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "tray.full.fill")
                                    .font(.title3)
                                    .foregroundStyle(.orange)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(stats.needsReview) hoá đơn chờ phân loại / duyệt")
                                        .font(.body.weight(.semibold))
                                    Text("Chưa duyệt = chưa phải chứng từ chính thức")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                        }
                    }
                }

                Section("Năm nay — \(String(stats.year))") {
                    HStack(spacing: 12) {
                        totalTile(kind: .personal, cents: stats.personal, month: stats.monthPersonal)
                        totalTile(kind: .business, cents: stats.business, month: stats.monthBusiness)
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                    .listRowBackground(Color.clear)
                    if stats.unknown != 0 {
                        Text("Chưa rõ: \(formatMoney(cents: stats.unknown))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if stats.missingImage > 0 {
                        Label("\(stats.missingImage) tờ năm nay thiếu ảnh gốc — mở tờ đó để gắn lại", systemImage: "photo.badge.exclamationmark")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                if !stats.topCategories.isEmpty {
                    Section("Chi nhiều nhất năm nay") {
                        let maxTotal = max(stats.topCategories.first?.total ?? 1, 1)
                        ForEach(stats.topCategories, id: \.name) { entry in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: Categories.icon(for: entry.name))
                                        .foregroundStyle(entry.kind.color)
                                        .frame(width: 22)
                                    Text(entry.name)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(formatMoney(cents: entry.total))
                                        .monospacedDigit()
                                        .font(.callout.weight(.semibold))
                                }
                                ProgressView(value: Double(max(entry.total, 0)), total: Double(maxTotal))
                                    .tint(entry.kind.color)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                if !receipts.isEmpty {
                    Section("Gần đây") {
                        ForEach(receipts.prefix(5)) { receipt in
                            NavigationLink {
                                ReceiptDetailView(receipt: receipt)
                            } label: {
                                ReceiptRowView(receipt: receipt)
                            }
                        }
                    }
                } else {
                    Section {
                        ContentUnavailableView(
                            "Chưa có hoá đơn nào",
                            systemImage: "doc.viewfinder",
                            description: Text("Bấm tab CHỤP ở dưới để quét tờ đầu tiên.")
                        )
                    }
                }

                Section {
                    Text("Đọc ngay trên máy — ảnh hoá đơn không rời khỏi iPhone. Ảnh gốc + bản sao lưu nằm trong thư mục của app (Files → Trên iPhone → Sổ Hóa Đơn).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Sổ Hóa Đơn")
        }
    }

    private func quickAction(_ title: String, _ icon: String, prominent: Bool = false,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title2)
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .foregroundStyle(prominent ? Color.white : Color.accentColor)
        }
        .buttonStyle(.plain)
        .glassEffect(prominent ? .regular.tint(Color.accentColor).interactive() : .regular.interactive(),
                     in: .rect(cornerRadius: 16))
    }

    /// iOS 26+: ô tổng dùng chất liệu kính Liquid Glass nhuộm màu loại.
    private func totalTile(kind: Classification, cents: Int, month: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: kind.iconName)
                Text(kind.label)
            }
            .font(.caption.bold())
            Text(formatMoney(cents: cents))
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text("Tháng này: \(formatMoney(cents: month))")
                .font(.caption2)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .opacity(0.85)
        }
        .foregroundStyle(kind.color)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(kind.color.opacity(0.18)), in: .rect(cornerRadius: 16))
    }
}

// MARK: - Báo Cáo Thuế (v0.2: tổng theo năm/mục/tháng + XUẤT CSV & TAX PACK)

struct ReportsView: View {
    @Query(sort: \Receipt.date, order: .reverse) private var receipts: [Receipt]
    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var isExporting = false
    @State private var exportItem: ExportItem? = nil
    @State private var exportError: String? = nil

    private var availableYears: [Int] {
        var years = Set(receipts.map(\.taxYear))
        years.insert(Calendar.current.component(.year, from: Date()))
        return years.sorted(by: >)
    }

    private struct YearReport {
        var receipts: [Receipt] = []
        var personal = 0
        var business = 0
        var unknown = 0
        var pending = 0
        var excluded = 0
        var businessMissingPurpose = 0
        var missingImage = 0
        var categoryRows: [(key: String, name: String, kind: Classification, scheduleLine: String?, total: Int, count: Int)] = []
        var months: [(month: Int, personal: Int, business: Int)] = []
    }

    /// Một lượt duyệt tính mọi số của năm đang chọn (năm thuế E6: anh sửa
    /// tay năm thuế thì tờ đi theo năm anh chọn, không theo ngày mua).
    private func computeReport() -> YearReport {
        var report = YearReport()
        var grouped: [String: (name: String, kind: Classification, total: Int, count: Int)] = [:]
        var monthTotals: [Int: (Int, Int)] = [:]
        let calendar = Calendar.current
        for receipt in receipts where receipt.taxYear == selectedYear {
            report.receipts.append(receipt)
            if receipt.status == .needsReview { report.pending += 1 }
            if receipt.excludedFromTotals { report.excluded += 1 }
            if !receiptHasOriginalImage(receipt) { report.missingImage += 1 }
            let amount = receipt.totalForSums
            let kind = receipt.classification
            switch kind {
            case .personal: report.personal += amount
            case .business:
                report.business += amount
                if receipt.businessPurpose.trimmingCharacters(in: .whitespaces).isEmpty {
                    report.businessMissingPurpose += 1
                }
            case .unknown: report.unknown += amount
            }
            let month = calendar.component(.month, from: receipt.date)
            let old = monthTotals[month] ?? (0, 0)
            if kind == .personal { monthTotals[month] = (old.0 + amount, old.1) }
            if kind == .business { monthTotals[month] = (old.0, old.1 + amount) }
            guard kind != .unknown, !receipt.excludedFromTotals else { continue }
            let name = receipt.category.isEmpty ? "Khác" : receipt.category
            let key = "\(receipt.classificationRaw)|\(name)"
            let entry = grouped[key] ?? (name: name, kind: kind, total: 0, count: 0)
            grouped[key] = (name: entry.name, kind: entry.kind, total: entry.total + amount, count: entry.count + 1)
        }
        report.categoryRows = grouped
            .map { key, value in
                (key: key, name: value.name, kind: value.kind,
                 scheduleLine: value.kind == .business ? Categories.scheduleCLine(forCategory: value.name) : nil,
                 total: value.total, count: value.count)
            }
            .sorted { a, b in
                if a.kind != b.kind { return a.kind == .business }
                return a.total > b.total
            }
        report.months = monthTotals.keys.sorted().map { m in
            (month: m, personal: monthTotals[m]?.0 ?? 0, business: monthTotals[m]?.1 ?? 0)
        }
        return report
    }

    var body: some View {
        let report = computeReport()
        NavigationStack {
            List {
                Section {
                    Picker("Năm thuế", selection: $selectedYear) {
                        ForEach(availableYears, id: \.self) { year in
                            Text(String(year)).tag(year)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Tổng năm \(String(selectedYear))") {
                    totalRow("CÁ NHÂN", "person.fill", Theme.personalColor, report.personal)
                    totalRow("BUSINESS", "briefcase.fill", Theme.businessColor, report.business)
                    if report.unknown != 0 {
                        totalRow("CHƯA RÕ", "questionmark.circle.fill", .secondary, report.unknown)
                    }
                    Text("\(report.receipts.count) hoá đơn · \(report.pending) tờ đang chờ duyệt" + (report.excluded > 0 ? " · \(report.excluded) tờ không tính" : ""))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if report.pending > 0 || report.businessMissingPurpose > 0 || report.missingImage > 0 {
                    Section("Nên xử lý trước khi gửi accountant") {
                        if report.pending > 0 {
                            Label("\(report.pending) tờ chưa duyệt", systemImage: "tray.full")
                        }
                        if report.businessMissingPurpose > 0 {
                            Label("\(report.businessMissingPurpose) tờ business thiếu mục đích", systemImage: "text.badge.xmark")
                        }
                        if report.missingImage > 0 {
                            Label("\(report.missingImage) tờ thiếu ảnh gốc", systemImage: "photo.badge.exclamationmark")
                        }
                    }
                    .font(.callout)
                    .foregroundStyle(.orange)
                }

                if !report.categoryRows.isEmpty {
                    Section("Theo mục (Schedule C worksheet)") {
                        ForEach(report.categoryRows, id: \.key) { row in
                            HStack {
                                Image(systemName: row.kind.iconName)
                                    .foregroundStyle(row.kind.color)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(row.name)
                                    Text("\(row.count) hoá đơn" + (row.scheduleLine.map { " · \($0)" } ?? ""))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(formatMoney(cents: row.total))
                                    .monospacedDigit()
                            }
                        }
                    }
                }

                if !report.months.isEmpty {
                    Section("Theo tháng (Cá nhân · Business)") {
                        ForEach(report.months, id: \.month) { row in
                            HStack {
                                Text("Tháng \(row.month)")
                                Spacer()
                                Text(formatMoney(cents: row.personal))
                                    .foregroundStyle(Theme.personalColor)
                                Text("·").foregroundStyle(.secondary)
                                Text(formatMoney(cents: row.business))
                                    .foregroundStyle(Theme.businessColor)
                            }
                            .font(.callout)
                            .monospacedDigit()
                        }
                    }
                }

                Section {
                    Button {
                        exportYear(report.receipts, taxPack: true)
                    } label: {
                        Label("Xuất Tax Pack \(String(selectedYear)) (ZIP: CSV + tổng hợp + ảnh gốc)", systemImage: "shippingbox.fill")
                    }
                    .disabled(report.receipts.isEmpty || isExporting)
                    Button {
                        exportYear(report.receipts, taxPack: false)
                    } label: {
                        Label("Chỉ xuất bảng CSV \(String(selectedYear))", systemImage: "tablecells")
                    }
                    .disabled(report.receipts.isEmpty || isExporting)
                    if isExporting {
                        HStack {
                            ProgressView()
                            Text("Đang đóng gói…").foregroundStyle(.secondary)
                        }
                    }
                    if let exportError {
                        Text(exportError).foregroundStyle(.red).font(.callout)
                    }
                } header: {
                    Text("Gửi accountant")
                } footer: {
                    Text("CSV mở được bằng Excel / Numbers / Google Sheets. Ảnh gốc trong Tax Pack được đặt tên theo ngày_tiệm_số tiền để accountant đối chiếu từng dòng. Xuất xong chọn Mail, AirDrop hoặc \"Lưu vào Tệp\".")
                }
            }
            .navigationTitle("Báo Cáo Thuế")
            .sheet(item: $exportItem) { item in
                ActivityView(items: [item.url])
            }
        }
    }

    private func totalRow(_ title: String, _ icon: String, _ color: Color, _ cents: Int) -> some View {
        HStack {
            Label(title, systemImage: icon)
                .foregroundStyle(color)
            Spacer()
            Text(formatMoney(cents: cents))
                .font(.body.weight(.semibold))
                .monospacedDigit()
        }
    }

    /// Chụp dữ liệu thành DTO trên luồng chính (SwiftData không an toàn
    /// đa luồng), rồi ghi file + nén ZIP ở luồng nền — giao diện không đứng.
    private func exportYear(_ list: [Receipt], taxPack: Bool) {
        exportError = nil
        isExporting = true
        ExportCenter.cleanExports()
        let year = selectedYear
        let dtos = list.sorted { $0.date < $1.date }.map { BackupReceipt($0) }
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<URL, Error> in
                do {
                    let url: URL
                    if taxPack {
                        url = try ExportCenter.buildTaxPack(year: year, receipts: dtos)
                    } else {
                        url = try ExportCenter.writeCSV(dtos, baseName: "SoHoaDon-\(year)")
                    }
                    return .success(url)
                } catch {
                    return .failure(error)
                }
            }.value
            isExporting = false
            switch result {
            case .success(let url):
                exportItem = ExportItem(url: url)
            case .failure(let error):
                exportError = "Không xuất được: \(error.localizedDescription)"
            }
        }
    }
}
