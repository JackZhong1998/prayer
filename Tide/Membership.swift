import UserNotifications
import SwiftUI
import StoreKit
import AuthenticationServices

@MainActor final class Membership: ObservableObject {
    static let ids = ["com.yuani.tide.roomwhale.yearly","com.yuani.tide.roomwhale.monthly"]
    @Published var products: [Product] = []
    @Published var premium = false
    @Published var notice = ""
    @Published var busy = false
    @Published var appleID = UserDefaults.standard.string(forKey: "appleSubject") ?? "" {
        didSet { UserDefaults.standard.set(appleID,forKey: "appleSubject") }
    }

    func observe() async {
        for await result in Transaction.updates {
            if case .verified(let transaction) = result, Self.ids.contains(transaction.productID) {
                await refresh()
                await transaction.finish()
            }
        }
    }
    func refresh() async {
        var entitled = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, Self.ids.contains(transaction.productID),
               transaction.revocationDate == nil, !transaction.isUpgraded { entitled = true }
        }
        premium = entitled
        if !appleID.isEmpty {
            let current = appleID
            if let state = try? await ASAuthorizationAppleIDProvider().credentialState(forUserID: current),
               state == .revoked || state == .notFound, appleID == current { appleID = "" }
        }
    }
    func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            products = try await Product.products(for: Self.ids).sorted { $0.price > $1.price }
            notice = products.isEmpty ? "Subscriptions are unavailable in this storefront. Free prayer is always open." : ""
        } catch { notice = "Couldn’t reach the App Store. Try again." }
    }
    func purchase(_ product: Product?) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if let product {
                switch try await product.purchase() {
                case .success(.verified(let transaction)):
                    await refresh()
                    await transaction.finish()
                    notice = premium ? "Your journey is unlocked." : "Checking your subscription…"
                case .pending: notice = "Awaiting approval."
                case .userCancelled: notice = ""
                default: notice = "Purchase not verified."
                }
            } else {
                try await AppStore.sync()
                await refresh()
                notice = premium ? "Purchases restored." : "No active subscription found."
            }
        } catch { notice = "Couldn’t complete the App Store request." }
    }
}

struct AccountPanel: View {
    @ObservedObject var account: Membership
    @State private var notice = ""
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.crop.circle").font(.system(size: 50)).foregroundStyle(Color.antiqueGold)
            Text("Your private space").editorial()
            Text("Backups are optional. Signing out leaves the journal on this device.").font(.callout)
            #if !PERSONAL_TEAM
            if account.appleID.isEmpty {
                SignInWithAppleButton(.continue) { request in
                    request.requestedScopes = []
                } onCompletion: { result in
                    if case .success(let auth) = result, let credential = auth.credential as? ASAuthorizationAppleIDCredential {
                        account.appleID = credential.user
                        notice = ""
                    } else { notice = "Sign-in did not complete." }
                }.signInWithAppleButtonStyle(.whiteOutline).frame(height: 50).clipShape(Capsule())
            } else {
                Button("Sign out") { account.appleID = "" }
            }
            #endif
            Text(notice).font(.caption)
        }
    }
}

struct SubscriptionPanel: View {
    @ObservedObject var store: Membership
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "sun.horizon").font(.largeTitle).foregroundStyle(Color.antiqueGold)
            Text("Prayer Corner Plus").eyebrow()
            Text(store.premium ? "Your journey is open" : "Keep going, one day at a time").editorial()
            Text("Continue days 3–7 with a new intention each day. Your journal and everyday prayers stay free.")
            if !store.premium {
                ForEach(store.products,id: \.id) { product in
                    Button(product.displayName + " · " + product.displayPrice + (product.id == Membership.ids.first ? " / year" : " / month")) {
                        Task { await store.purchase(product) }
                    }.buttonStyle(GoldButton()).disabled(store.busy)
                }
                if store.products.isEmpty && !store.busy {
                    Button("Reload plans") { Task { await store.load() } }
                }
                Text("Renews automatically until canceled in Apple subscriptions.").font(.caption)
            }
            if store.busy { ProgressView() }
            if !store.notice.isEmpty { Text(store.notice).font(.callout) }
            Button("Restore purchases") { Task { await store.purchase(nil) } }.disabled(store.busy)
            Link("Manage subscriptions",destination: URL(string:"https://apps.apple.com/account/subscriptions")!)
            Link("Terms of use",destination: URL(string:"https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
            Text("Purchase verification uses the App Store. Your prayer text is never sent to the store.").font(.caption)
        }.task { await store.load() }
    }
}

struct CloudAccount: View {
    let diary: Diary
    let restore: (Diary) -> Bool
    @State private var email = ""
    @State private var password = ""
    @State private var session = GuideAPI.login
    @State private var status = ""
    @State private var busy = false
    @State private var action = ""
    @State private var confirming = false
    @AppStorage("prayerCloudOptIn") private var enabled = false
    @AppStorage("todayShareRecent") private var shareRecent = false
    @AppStorage("usePrayerHistory") private var history = false
    var body: some View {
        VStack(spacing: 14) {
            if let session {
                Text(session.email).font(.headline)
                Text("Backups include intentions, reflections, verses and journey history. Only back up this phone’s journal if it belongs to you.").font(.footnote)
                Button("Back up journal") { ask("backup") }.buttonStyle(GoldButton())
                Button("Restore from cloud") { ask("restore") }
                Button("Delete cloud backup",role:.destructive) { ask("delete") }
                Button("Sign out") { run("logout") }
            } else {
                TextField("Email",text:$email).keyboardType(.emailAddress).textContentType(.username)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField("Password",text:$password).textContentType(.password)
                Button("Sign in") { run("signin") }.buttonStyle(GoldButton())
                Button("Create account") { run("signup") }
            }
            if busy { ProgressView() }
            Text(status).font(.callout)
        }.textFieldStyle(.roundedBorder).disabled(busy)
        .alert(action == "restore" ? "Replace this phone’s journal with the backup?" : action == "backup" ? "Replace your cloud backup with this journal?" : "Delete your cloud backup?",isPresented:$confirming) {
            Button("Cancel",role:.cancel) {}
            Button("Continue",role:.destructive) { run(action) }
        }
    }
    private func ask(_ value: String) {
        action = value
        confirming = true
    }
    private func run(_ operation: String) {
        busy = true
        status = ""
        Task {
            defer { busy = false }
            do {
                if operation == "logout" {
                    _ = try? await GuideAPI.client.send(["action":"logout"])
                    guard GuideAPI.store("") else { throw URLError(.cannotCreateFile) }
                    session = nil
                    enabled = false
                    shareRecent = false
                    history = false
                    return
                }
                if session == nil {
                    let data = try await GuideAPI.request(["action":operation,"email":email.trimmingCharacters(in:.whitespacesAndNewlines),"password":password])
                    password = ""
                    if (try? JSONSerialization.jsonObject(with:data) as? [String:Bool])?["confirmation"] == true {
                        status = "Check your email, then sign in."
                        return
                    }
                    try GuideAPI.saveSession(data)
                    session = GuideAPI.login
                    return
                }
                var body: [String:Any] = ["action":operation]
                if operation == "backup" {
                    body["diary"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(diary))
                }
                let data = try await GuideAPI.client.send(body)
                if operation == "restore" {
                    let incoming = try JSONDecoder().decode(Diary.self,from:data)
                    guard Set(incoming.entries.map(\.id)).count == incoming.entries.count,
                          incoming.entries.allSatisfy({ $0.plan?.valid ?? true }) else { throw URLError(.cannotParseResponse) }
                    guard restore(incoming) else { return }
                    let ids = diary.entries.map { $0.id.uuidString }
                    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:ids)
                    status = "Journal restored. Local reminders cleared."
                } else { status = operation == "backup" ? "Backup saved." : "Backup deleted." }
            } catch { status = error.localizedDescription }
        }
    }
}
