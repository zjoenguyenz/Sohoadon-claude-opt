import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Tab "Thẻ & Cài Đặt":
/// - Đăng ký đuôi thẻ debit: thêm / sửa / NGƯNG (không xoá đuôi đã có hoá đơn).
///   Đổi loại 1 thẻ -> app hỏi rõ "chỉ từ nay, hay xếp lại hoá đơn cũ của thẻ này?".
/// - Cài Đặt: khoá Face ID, ghi chú lưu trữ.
struct CardsView: View {
    @Query(sort: \CardTail.createdAt) private var cardTails: [CardTail]
    @Environment(\.modelContext) private var modelContext
    @AppStorage("faceIDLockEnabled") private var lockEnabled = true
    @AppStorage("lockGraceSeconds") private var lockGraceSeconds = 0

    @State private var formTarget: CardFormTarget? = nil
    @State private var pendingKindChange: PendingKindChange? = nil

    private var activeCards: [CardTail] { cardTails.filter { !$0.archived } }
    private var archivedCards: [CardTail] { cardTails.filter { $0.archived } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(activeCards) { card in
                        cardRow(card)
                    }
                } header: {
                    Text("Thẻ đang dùng")
                } footer: {
                    Text("App chỉ nhớ 4 số cuối + hãng thẻ — không bao giờ cần số thẻ đầy đủ. Đuôi thẻ là GỢI Ý phân loại, anh luôn đổi được từng hoá đơn.")
                }

                if !archivedCards.isEmpty {
                    Section("Thẻ đã ngưng dùng") {
                        ForEach(archivedCards) { card in
                            cardRow(card)
                        }
                    }
                }

                Section {
                    Button {
                        formTarget = .new
                    } label: {
                        Label("Thêm đuôi thẻ", systemImage: "plus.circle.fill")
                    }
                }

                Section {
                    NavigationLink {
                        StorageSettingsView()
                    } label: {
                        Label("Lưu trữ & Sao lưu", systemImage: "externaldrive.fill.badge.timemachine")
                    }
                } footer: {
                    Text("Sao lưu tự động mỗi ngày, xuất trọn gói ZIP, khôi phục, dọn file thừa.")
                }

                Section {
                    Toggle(isOn: $lockEnabled) {
                        Label("Khoá bằng Face ID", systemImage: "faceid")
                    }
                    if lockEnabled {
                        Picker(selection: $lockGraceSeconds) {
                            Text("Ngay lập tức").tag(0)
                            Text("Sau 1 phút").tag(60)
                            Text("Sau 5 phút").tag(300)
                            Text("Sau 15 phút").tag(900)
                        } label: {
                            Label("Khoá lại khi rời app", systemImage: "timer")
                        }
                    }
                } header: {
                    Text("Bảo mật")
                } footer: {
                    Text("Bật khoá: mở app phải xác nhận Face ID hoặc mật mã máy; màn chuyển app được che mờ. Máy không có Face ID/mật mã thì app mở bình thường, không khoá cứng.")
                }

                Section("Về app") {
                    LabeledContent("Phiên bản", value: ExportFormat.appVersion)
                    LabeledContent("Bộ đọc", value: currentParserVersion)
                    LabeledContent("Nơi lưu ảnh gốc", value: "Files → Sổ Hóa Đơn")
                    LabeledContent("Đọc hoá đơn", value: "Ngay trên máy")
                }
            }
            .navigationTitle("Thẻ & Cài Đặt")
            .sheet(item: $formTarget) { target in
                CardFormView(target: target, existingTails: cardTails) { data in
                    handleFormData(data)
                }
            }
            .confirmationDialog(
                "Đổi loại thẻ •• \(pendingKindChange?.last4 ?? "")?",
                isPresented: Binding(
                    get: { pendingKindChange != nil },
                    set: { if !$0 { pendingKindChange = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Chỉ áp dụng từ nay") {
                    if let pending = pendingKindChange { applyCardChange(pending, reclassifyOld: false) }
                    pendingKindChange = nil
                }
                Button("Xếp lại cả hoá đơn cũ của thẻ này") {
                    if let pending = pendingKindChange { applyCardChange(pending, reclassifyOld: true) }
                    pendingKindChange = nil
                }
                Button("Huỷ", role: .cancel) { pendingKindChange = nil }
            } message: {
                Text("Hoá đơn cũ của thẻ này giữ nguyên phân loại đã lưu, trừ khi anh chọn xếp lại.")
            }
        }
    }

    // MARK: Dòng thẻ — vẽ như thẻ vật lý (học Apple Wallet)

    private func cardRow(_ card: CardTail) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(card.kind.color)
                    .frame(width: 86, height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Image(systemName: card.kind.iconName)
                    Text("•• \(card.last4)")
                        .font(.caption.bold())
                        .monospacedDigit()
                }
                .foregroundStyle(.white)
                .frame(width: 86, alignment: .leading)
                .padding(.leading, 10)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(card.brand.isEmpty ? "Thẻ" : card.brand)
                    .font(.body.weight(.semibold))
                Text(card.kind.label + (card.archived ? " · đã ngưng" : ""))
                    .font(.caption)
                    .foregroundStyle(card.kind.color)
            }
            Spacer()
            Menu {
                Button("Sửa thẻ") { formTarget = .edit(card) }
                if card.archived {
                    Button("Dùng lại thẻ này") { setArchived(card, false) }
                } else {
                    Button("Ngưng dùng thẻ này") { setArchived(card, true) }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
            }
        }
        .padding(.vertical, 4)
        .opacity(card.archived ? 0.6 : 1.0)
    }

    private func setArchived(_ card: CardTail, _ archived: Bool) {
        card.archived = archived
        try? modelContext.save()
    }

    // MARK: Xử lý form thêm/sửa

    private func handleFormData(_ data: CardFormData) {
        if let card = data.existingCard {
            if card.kind != data.kind {
                // Đổi loại: không tự áp — hỏi anh trước qua confirmationDialog.
                pendingKindChange = PendingKindChange(card: card, brand: data.brand, kind: data.kind, last4: card.last4)
            } else {
                card.brand = data.brand
                try? modelContext.save()
            }
        } else {
            let card = CardTail()
            card.last4 = data.last4
            card.brand = data.brand
            card.kind = data.kind
            modelContext.insert(card)
            try? modelContext.save()
        }
    }

    private func applyCardChange(_ pending: PendingKindChange, reclassifyOld: Bool) {
        pending.card.brand = pending.brand
        pending.card.kind = pending.kind
        if reclassifyOld {
            let last4 = pending.last4
            // Lọc trong bộ nhớ thay cho #Predicate (tránh phụ thuộc macro với optional).
            let all = (try? modelContext.fetch(FetchDescriptor<Receipt>())) ?? []
            for receipt in all where receipt.cardLast4 == last4 {
                receipt.classification = pending.kind
                receipt.classificationReason = "Xếp lại theo thẻ •• \(last4) — anh chọn đổi cả hoá đơn cũ"
            }
        }
        try? modelContext.save()
    }
}

// MARK: - Dữ liệu trung gian của form thẻ

struct CardFormData {
    var existingCard: CardTail? = nil
    var last4: String
    var brand: String
    var kind: Classification
}

struct PendingKindChange {
    var card: CardTail
    var brand: String
    var kind: Classification
    var last4: String
}

enum CardFormTarget: Identifiable {
    case new
    case edit(CardTail)

    var id: String {
        switch self {
        case .new: return "new"
        case .edit(let card): return "edit-\(card.last4)-\(card.createdAt.timeIntervalSince1970)"
        }
    }
}

// MARK: - Form thêm / sửa thẻ

struct CardFormView: View {
    var target: CardFormTarget
    var existingTails: [CardTail]
    var onComplete: (CardFormData) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var last4Text: String
    @State private var brandText: String
    @State private var selectedKind: Classification
    @State private var errorText: String? = nil

    init(target: CardFormTarget, existingTails: [CardTail], onComplete: @escaping (CardFormData) -> Void) {
        self.target = target
        self.existingTails = existingTails
        self.onComplete = onComplete
        switch target {
        case .new:
            _last4Text = State(initialValue: "")
            _brandText = State(initialValue: "")
            _selectedKind = State(initialValue: .business)
        case .edit(let card):
            _last4Text = State(initialValue: card.last4)
            _brandText = State(initialValue: card.brand)
            _selectedKind = State(initialValue: card.kind == .unknown ? .personal : card.kind)
        }
    }

    private var isEditing: Bool {
        if case .edit = target { return true }
        return false
    }

    private var editedCard: CardTail? {
        if case .edit(let card) = target { return card }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("4 số cuối của thẻ") {
                    TextField("VD: 2586", text: $last4Text)
                        .keyboardType(.numberPad)
                        .monospacedDigit()
                        .disabled(isEditing) // đổi đuôi = thêm thẻ mới, không sửa đuôi của thẻ cũ
                    TextField("Hãng / nhãn (VD: Mastercard Debit)", text: $brandText)
                }
                Section("Thẻ này dùng cho") {
                    Picker("Loại", selection: $selectedKind) {
                        Text("CÁ NHÂN").tag(Classification.personal)
                        Text("BUSINESS").tag(Classification.business)
                    }
                    .pickerStyle(.segmented)
                    Text("Hoá đơn trả bằng thẻ này sẽ được GỢI Ý xếp vào loại trên — anh luôn đổi được từng tờ.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let errorText {
                    Section {
                        Text(errorText).foregroundStyle(.red).font(.callout)
                    }
                }
                Section {
                    Button("Lưu thẻ") { submit() }
                        .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle(isEditing ? "Sửa Thẻ" : "Thêm Thẻ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { dismiss() }
                }
            }
        }
    }

    private func submit() {
        let digits = last4Text.filter { $0.isNumber }
        guard digits.count == 4 else {
            errorText = "Anh nhập đúng 4 số cuối của thẻ giúp em."
            return
        }
        if !isEditing, existingTails.contains(where: { $0.last4 == digits && !$0.archived }) {
            errorText = "Đuôi \(digits) đã có trong danh sách thẻ đang dùng."
            return
        }
        let data = CardFormData(
            existingCard: editedCard,
            last4: digits,
            brand: brandText.trimmingCharacters(in: .whitespaces),
            kind: selectedKind
        )
        onComplete(data)
        dismiss()
    }
}

// MARK: - v0.2: Lưu trữ & Sao lưu

struct StorageSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var receipts: [Receipt]
    @AppStorage(BackupManager.autoBackupEnabledKey) private var autoBackup = true

    @State private var stats: StorageStats? = nil
    @State private var backups: [BackupInfo] = []
    @State private var message: String? = nil
    @State private var errorText: String? = nil
    @State private var isWorking = false
    @State private var exportItem: ExportItem? = nil
    @State private var showRestoreImporter = false
    @State private var showOrphanConfirm = false

    var body: some View {
        List {
            Section("Tổng quan") {
                LabeledContent("Số hoá đơn", value: "\(receipts.count)")
                if let stats {
                    LabeledContent("Ảnh / file gốc", value: "\(stats.imageFileCount) file · \(formatBytes(stats.imageBytes))")
                    LabeledContent("Bản sao lưu", value: "\(stats.backupCount) bản · \(formatBytes(stats.backupBytes))")
                } else {
                    HStack { ProgressView(); Text("Đang đo dung lượng…").foregroundStyle(.secondary) }
                }
            }

            Section {
                Toggle(isOn: $autoBackup) {
                    Label("Tự sao lưu mỗi ngày", systemImage: "clock.arrow.circlepath")
                }
                Button {
                    backupNow()
                } label: {
                    Label("Sao lưu ngay", systemImage: "arrow.down.doc.fill")
                }
                .disabled(isWorking)
                Button {
                    exportFullArchive()
                } label: {
                    Label("Xuất trọn gói (ZIP: dữ liệu + mọi ảnh gốc)", systemImage: "shippingbox.fill")
                }
                .disabled(isWorking || receipts.isEmpty)
            } header: {
                Text("Sao lưu")
            } footer: {
                Text("Bản sao lưu nằm ở Files → Trên iPhone → Sổ Hóa Đơn → Backups, đi kèm bản sao lưu iPhone. Nên định kỳ xuất trọn gói ZIP ra iCloud Drive / máy tính để phòng mất máy. App chỉ tự dọn bản sao lưu TỰ ĐỘNG cũ (giữ 14 bản), không bao giờ xoá bản anh bấm tay.")
            }

            if !backups.isEmpty {
                Section("Các bản sao lưu") {
                    ForEach(backups) { info in
                        HStack {
                            Image(systemName: info.isAuto ? "clock.arrow.circlepath" : "hand.tap")
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(info.date, format: .dateTime.day().month().year().hour().minute())
                                Text((info.isAuto ? "Tự động" : "Bấm tay") + " · " + formatBytes(info.size))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            ShareLink(item: info.url) {
                                Image(systemName: "square.and.arrow.up")
                            }
                            .buttonStyle(.borderless)
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                try? FileManager.default.removeItem(at: info.url)
                                refresh()
                            } label: {
                                Label("Xoá", systemImage: "trash")
                            }
                        }
                    }
                }
            }

            Section {
                Button {
                    showRestoreImporter = true
                } label: {
                    Label("Khôi phục từ bản sao lưu…", systemImage: "arrow.uturn.backward.circle")
                }
                .disabled(isWorking)
            } header: {
                Text("Khôi phục")
            } footer: {
                Text("Chọn file .json sao lưu (có thể chọn kèm các ảnh trong thư mục ReceiptImages của gói ZIP đã giải nén). Khôi phục chỉ THÊM tờ còn thiếu — không ghi đè, không xoá tờ đang có.")
            }

            if let stats, !stats.orphanNames.isEmpty {
                Section {
                    Button(role: .destructive) {
                        showOrphanConfirm = true
                    } label: {
                        Label("Dọn \(stats.orphanNames.count) file thừa (\(formatBytes(stats.orphanBytes)))", systemImage: "trash.slash")
                    }
                } header: {
                    Text("Dọn dẹp")
                } footer: {
                    Text("File ảnh trong kho không thuộc hoá đơn nào (vd quét rồi bỏ không lưu ở bản cũ), đã quá 1 ngày.")
                }
            }

            if isWorking {
                Section { HStack { ProgressView(); Text("Đang xử lý…").foregroundStyle(.secondary) } }
            }
            if let message {
                Section { Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
            }
            if let errorText {
                Section { Label(errorText, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) }
            }
        }
        .navigationTitle("Lưu trữ & Sao lưu")
        .navigationBarTitleDisplayMode(.inline)
        .task { refresh() }
        .refreshable { refresh() }
        .sheet(item: $exportItem) { item in
            ActivityView(items: [item.url])
        }
        .fileImporter(isPresented: $showRestoreImporter,
                      allowedContentTypes: [.json, .jpeg, .png, .heic, .pdf],
                      allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): restore(urls)
            case .failure(let error): errorText = "Không mở được file: \(error.localizedDescription)"
            }
        }
        .confirmationDialog("Xoá vĩnh viễn \(stats?.orphanNames.count ?? 0) file thừa?",
                            isPresented: $showOrphanConfirm, titleVisibility: .visible) {
            Button("Xoá file thừa", role: .destructive) { deleteOrphans() }
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text("Các file này không gắn với hoá đơn nào trong sổ.")
        }
    }

    private func referencedFileNames() -> Set<String> {
        var names = Set<String>()
        for receipt in receipts {
            for name in receipt.evidenceFileNames { names.insert(name) }
        }
        return names
    }

    private func refresh() {
        backups = BackupManager.listBackups()
        let referenced = referencedFileNames()
        Task {
            let computed = await Task.detached(priority: .utility) {
                StorageStats.compute(referenced: referenced)
            }.value
            stats = computed
        }
    }

    private func clearMessages() {
        message = nil
        errorText = nil
    }

    private func backupNow() {
        clearMessages()
        do {
            let url = try BackupManager.writeBackup(context: modelContext, auto: false)
            message = "Đã sao lưu: \(url.lastPathComponent)"
        } catch {
            errorText = "Sao lưu thất bại: \(error.localizedDescription)"
        }
        refresh()
    }

    private func exportFullArchive() {
        clearMessages()
        isWorking = true
        ExportCenter.cleanExports()
        let backupURL: URL
        do {
            backupURL = try BackupManager.writeBackup(context: modelContext, auto: false)
        } catch {
            isWorking = false
            errorText = "Sao lưu thất bại: \(error.localizedDescription)"
            return
        }
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<URL, Error> in
                do {
                    let url = try ExportCenter.buildFullArchive(backupURL: backupURL)
                    return .success(url)
                } catch {
                    return .failure(error)
                }
            }.value
            isWorking = false
            switch result {
            case .success(let url): exportItem = ExportItem(url: url)
            case .failure(let error): errorText = "Không tạo được gói ZIP: \(error.localizedDescription)"
            }
            refresh()
        }
    }

    private func restore(_ urls: [URL]) {
        clearMessages()
        do {
            let report = try BackupManager.restore(from: urls, context: modelContext)
            message = report.summary
        } catch {
            errorText = error.localizedDescription
        }
        refresh()
    }

    private func deleteOrphans() {
        guard let stats else { return }
        // Kiểm lại ngay trước khi xoá: chỉ xoá file VẪN không thuộc tờ nào.
        let referenced = referencedFileNames()
        var removed = 0
        for name in stats.orphanNames where !referenced.contains(name) {
            ImageStore.delete(fileName: name)
            removed += 1
        }
        message = "Đã dọn \(removed) file thừa."
        refresh()
    }
}
