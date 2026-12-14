import SwiftUI
import SwiftData

// MARK: - Модель данных (хранится в SwiftData)

@Model
final class Trial {
    var name: String
    var endDate: Date
    var price: Double
    var currency: String
    var email: String?
    var isCancelled: Bool

    init(name: String, endDate: Date, price: Double, currency: String,
         email: String? = nil, isCancelled: Bool = false) {
        self.name = name
        self.endDate = endDate
        self.price = price
        self.currency = currency
        self.email = email
        self.isCancelled = isCancelled
    }
}

extension Trial {
    // Дата через N дней в нужный час (учебные данные не должны устаревать)
    static func inDays(_ days: Int, hour: Int) -> Date {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: days, to: Date())!
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
    }

    var priceText: String { "\(price.formatted()) \(currency)" }

    // Остаток считается из endDate и не хранится
    var timeLeftText: String {
        let parts = Calendar.current.dateComponents([.day, .hour], from: Date(), to: endDate)
        let days = parts.day ?? 0
        let hours = parts.hour ?? 0
        if days > 0 { return "ещё \(days) дн." }
        if hours > 0 { return "ещё \(hours) ч" }
        return "скоро закончится"
    }

    // Новые экземпляры при каждом вызове: модели SwiftData нельзя хранить в static let
    static func makeSamples() -> [Trial] {
        [
            Trial(name: "Midjourney", endDate: inDays(1, hour: 18), price: 10, currency: "USD", email: "work.alias@gmail.com"),
            Trial(name: "Notion AI", endDate: inDays(3, hour: 9), price: 4500, currency: "₸", email: "student.tu@gmail.com"),
            Trial(name: "Adobe Creative Cloud (все приложения)", endDate: inDays(6, hour: 12), price: 54.99, currency: "USD"),
            Trial(name: "Spotify Premium", endDate: inDays(9, hour: 20), price: 1790, currency: "₸", email: "music.alias@gmail.com"),
            Trial(name: "Canva", endDate: inDays(13, hour: 10), price: 3900, currency: "₸", email: "design.alias@gmail.com")
        ]
    }
}

// Тёмный оранжевый: белый текст на нём читается лучше, чем на системном оранжевом
extension Color {
    static let accentDark = Color(red: 0.75, green: 0.35, blue: 0.0)
}

// MARK: - Экран: Ближайшие

struct TrialListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Trial> { $0.isCancelled == false },
           sort: \Trial.endDate)
    private var trials: [Trial]
    @State private var showingAdd = false
    @State private var toastText: String?

    var body: some View {
        NavigationStack {
            List(trials) { trial in
                NavigationLink {
                    TrialDetailView(trial: trial)
                } label: {
                    TrialRow(trial: trial)
                }
            }
            .overlay {
                if trials.isEmpty {
                    ContentUnavailableView {
                        Label("Пока ничего нет", systemImage: "bell")
                    } description: {
                        Text("Добавьте первый пробный период")
                    } actions: {
                        Button("Добавить пробный период") { showingAdd = true }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.accentDark)
                    }
                }
            }
            .overlay(alignment: .bottom) {
                if let toastText {
                    Text(toastText)
                        .font(.callout.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color(red: 0.11, green: 0.16, blue: 0.29), in: Capsule())
                        .padding(.bottom, 12)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut, value: toastText)
            .task(id: toastText) {
                guard toastText != nil else { return }
                try? await Task.sleep(for: .seconds(2.5))
                toastText = nil
            }
            .navigationTitle("Ближайшие")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Добавить пробный период")
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddTrialView { newTrial in
                    modelContext.insert(newTrial)   // запись сохраняется в базе
                    toastText = "Добавлено: \(newTrial.name)"
                    AccessibilityNotification.Announcement("Добавлено: \(newTrial.name)").post()
                }
            }
        }
    }
}

struct TrialRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let trial: Trial

    private var subtitle: String {
        "\(trial.timeLeftText) · \(trial.endDate.formatted(date: .abbreviated, time: .shortened))"
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // Крупный шрифт: всё в столбик, чтобы название и цена не накладывались
                VStack(alignment: .leading, spacing: 4) {
                    Text(trial.name).font(.headline)
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                    Text(trial.priceText)
                }
            } else {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(trial.name).font(.headline)
                        Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(trial.priceText)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Экран: Отменённые

struct CancelledListView: View {
    @Query(filter: #Predicate<Trial> { $0.isCancelled == true },
           sort: \Trial.endDate, order: .reverse)
    private var trials: [Trial]

    var body: some View {
        NavigationStack {
            List(trials) { trial in
                NavigationLink {
                    TrialDetailView(trial: trial)
                } label: {
                    TrialRow(trial: trial)
                }
            }
            .overlay {
                if trials.isEmpty {
                    ContentUnavailableView("Нет отменённых",
                                           systemImage: "checkmark.circle",
                                           description: Text("Здесь появятся подписки, отмеченные как отменённые"))
                }
            }
            .navigationTitle("Отменённые")
        }
    }
}

// MARK: - Экран: Новый триал

struct AddTrialView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (Trial) -> Void

    @State private var name = ""
    @State private var endDate = Date().addingTimeInterval(24 * 3600)
    @State private var priceText = ""
    @State private var currency = "USD"
    @State private var email = ""

    private let currencies = ["USD", "₸", "EUR", "RUB"]

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Сервис") {
                    TextField("Название", text: $name)
                }
                Section {
                    DatePicker("Когда закончится триал",
                               selection: $endDate,
                               displayedComponents: [.date, .hourAndMinute])
                } footer: {
                    Text("Проверьте дату: по ней приложение напомнит о списании")
                }
                Section("Цена") {
                    TextField("Сумма", text: $priceText)
                        .keyboardType(.decimalPad)
                    Picker("Валюта", selection: $currency) {
                        ForEach(currencies, id: \.self) { Text($0) }
                    }
                }
                Section("Аккаунт / email (необязательно)") {
                    TextField("name@mail.com", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle("Новый триал")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let cleanEmail = email.trimmingCharacters(in: .whitespaces)
        let price = Double(priceText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let trial = Trial(name: name.trimmingCharacters(in: .whitespaces),
                          endDate: endDate,
                          price: price,
                          currency: currency,
                          email: cleanEmail.isEmpty ? nil : cleanEmail)
        onSave(trial)
        dismiss()
    }
}

// MARK: - Экран: Карточка записи

struct TrialDetailView: View {
    let trial: Trial

    var body: some View {
        List {
            Section {
                LabeledContent("Закончится", value: trial.endDate.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("Цена", value: trial.priceText)
                LabeledContent("Аккаунт / email", value: trial.email ?? "не указан")
            }

            if !trial.isCancelled {
                Section {
                    Text("1. Отмените подписку в самом сервисе\n2. Затем нажмите кнопку ниже")
                        .font(.callout.bold())
                }
            }

            Section {
                Button {
                    withAnimation { trial.isCancelled = true }   // сохраняется в базе
                } label: {
                    Text(trial.isCancelled ? "Отмечено как отменённая" : "Я отменил(а) в сервисе")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.accentDark)
                .disabled(trial.isCancelled)
                .listRowBackground(Color.clear)
            }
        }
        .navigationTitle(trial.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Вход в приложение

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("didSeedSamples") private var didSeedSamples = false

    var body: some View {
        TabView {
            TrialListView()
                .tabItem { Label("Ближайшие", systemImage: "clock") }
            CancelledListView()
                .tabItem { Label("Отменённые", systemImage: "checkmark.circle") }
        }
        .tint(Color.accentDark)
        .onAppear(perform: seedIfNeeded)
    }

    // Учебные записи добавляются один раз, при первом запуске
    private func seedIfNeeded() {
        guard !didSeedSamples else { return }
        for trial in Trial.makeSamples() { modelContext.insert(trial) }
        didSeedSamples = true
    }
}

@main
struct TrialWatcherApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Trial.self)
    }
}

#Preview("Приложение") {
    ContentView()
        .modelContainer(for: Trial.self, inMemory: true)
}

#Preview("Новый триал") {
    AddTrialView { _ in }
}
