import SwiftUI

// MARK: - SOS History Screen

struct SOSHistoryView: View {
    @Binding var router: AppRoute
    @StateObject private var vm = SOSHistoryViewModel()

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                Group {
                    if vm.isLoading { ProgressView().tint(Color(hex: "#E10600")) }
                    else if vm.items.isEmpty {
                        VStack(spacing: 16) {
                            Image(systemName: "clock.badge.checkmark").font(.system(size: 50)).foregroundStyle(.gray)
                            Text("No SOS Events").font(.headline).foregroundColor(.white)
                            Text("Your SOS history will appear here").font(.subheadline).foregroundColor(.gray)
                        }
                    } else {
                        List(vm.items) { item in
                            SOSHistoryRow(item: item)
                                .listRowBackground(Color.white.opacity(0.05))
                                .listRowSeparatorTint(.white.opacity(0.1))
                        }
                        .listStyle(.plain)
                        .refreshable { await vm.load() }
                    }
                }
            }
            .navigationTitle("SOS History")
            .navigationBarTitleDisplayMode(.large)
        }
        .task { await vm.load() }
    }
}

struct SOSHistoryRow: View {
    let item: SosHistoryItem
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(item.triggerType.replacingOccurrences(of: "_", with: " ").capitalized)
                    .font(.headline.bold()).foregroundColor(.white)
                Spacer()
                StatusBadge(status: item.status)
            }
            if let address = item.address {
                Label(address, systemImage: "location.fill").font(.caption).foregroundColor(.gray)
            }
            Text(item.triggeredAt).font(.caption2).foregroundColor(.gray.opacity(0.7))
        }
        .padding(.vertical, 8)
    }
}

struct StatusBadge: View {
    let status: String
    var color: Color { status == "resolved" ? .green : status == "dispatched" ? Color(hex: "#E10600") : .orange }
    var body: some View {
        Text(status.capitalized)
            .font(.caption.bold())
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(color.opacity(0.2)).foregroundColor(color)
            .cornerRadius(8)
    }
}

@MainActor
final class SOSHistoryViewModel: ObservableObject {
    @Published var items: [SosHistoryItem] = []; @Published var isLoading = false
    private let repo = ServiceLocator.shared.sosRepository
    func load() async {
        isLoading = true
        if case .success(let list) = await repo.getHistory() { items = list.sorted { $0.triggeredAt > $1.triggeredAt } }
        isLoading = false
    }
}

// MARK: - Trusted Contacts Screen

struct TrustedContactsView: View {
    @Binding var router: AppRoute
    @StateObject private var vm = ContactsViewModel()
    @State private var showAdd = false; @State private var newName = ""; @State private var newPhone = ""

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                List(vm.contacts) { contact in
                    ContactRow(contact: contact) { vm.delete(contact: contact) }
                        .listRowBackground(Color.white.opacity(0.05))
                        .listRowSeparatorTint(.white.opacity(0.1))
                }
                .listStyle(.plain)
                .refreshable { await vm.load() }
            }
            .navigationTitle("Trusted Contacts")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showAdd = true } label: { Image(systemName: "plus").foregroundColor(Color(hex: "#E10600")) }
                }
            }
            .sheet(isPresented: $showAdd) {
                AddContactSheet(name: $newName, phone: $newPhone) {
                    Task { await vm.add(name: newName, phone: newPhone) { id, phone, name, expires in
                        showAdd = false
                        router = .contactOtpVerification(contactId: id, phone: phone, name: name, expiresInSeconds: expires)
                    }}
                }
            }
        }
        .task { await vm.load() }
    }
}

struct ContactRow: View {
    let contact: ContactItem; let onDelete: () -> Void
    var body: some View {
        HStack(spacing: 16) {
            Circle().fill(Color(hex: "#E10600").opacity(0.2)).frame(width: 46, height: 46)
                .overlay(Text(String(contact.name.prefix(1))).font(.headline.bold()).foregroundColor(Color(hex: "#E10600")))
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(contact.name).font(.headline).foregroundColor(.white)
                    if contact.isPrimary == true {
                        Text("PRIMARY").font(.caption2.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color(hex: "#E10600").opacity(0.2)).foregroundColor(Color(hex: "#E10600")).cornerRadius(4)
                    }
                }
                Text(contact.phoneNumber).font(.caption).foregroundColor(.gray)
            }
            Spacer()
            Image(systemName: contact.isVerified == true ? "checkmark.seal.fill" : "clock.fill")
                .foregroundColor(contact.isVerified == true ? .green : .orange)
        }
        .padding(.vertical, 6)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) { onDelete() } label: { Label("Delete", systemImage: "trash") }
        }
    }
}

struct AddContactSheet: View {
    @Binding var name: String; @Binding var phone: String; let onAdd: () -> Void
    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 20) {
                    AsfalisTextField(placeholder: "Full Name", text: $name).padding(.horizontal, 24)
                    AsfalisTextField(placeholder: "Phone Number", text: $phone, keyboardType: .phonePad).padding(.horizontal, 24)
                    Button("Add Contact", action: onAdd)
                        .font(.headline).foregroundColor(.white)
                        .frame(maxWidth: .infinity).padding()
                        .background(Color(hex: "#E10600")).cornerRadius(14).padding(.horizontal, 24)
                    Spacer()
                }
                .padding(.top, 24)
            }
            .navigationTitle("Add Contact")
        }
    }
}

@MainActor
final class ContactsViewModel: ObservableObject {
    @Published var contacts: [ContactItem] = []
    private let repo = ServiceLocator.shared.contactsRepository
    func load() async {
        if case .success(let list) = await repo.getContacts() { contacts = list }
    }
    func add(name: String, phone: String, onOtp: @escaping (String, String, String, Int) -> Void) async {
        if case .success(let data) = await repo.addContact(name: name, phoneNumber: phone) {
            onOtp(data.contactId, phone, name, data.expiresInSeconds ?? 300)
        }
    }
    func delete(contact: ContactItem) {
        contacts.removeAll { $0.id == contact.id }
        Task { let _ = await repo.deleteContact(contactId: contact.contactId) }
    }
}

// MARK: - Contact OTP Verification

struct ContactOtpVerificationView: View {
    let contactId: String; let phone: String; let name: String; let initialExpiresInSeconds: Int
    @Binding var router: AppRoute
    @State private var otp = ""; @State private var isLoading = false; @State private var error: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 28) {
                Spacer()
                Image(systemName: "person.badge.shield.checkmark.fill").font(.system(size: 52))
                    .foregroundStyle(Color(hex: "#E10600"))
                Text("Verify \(name)").font(.title.bold()).foregroundColor(.white)
                Text("Enter the OTP sent to \(phone)").foregroundColor(.gray)
                AsfalisTextField(placeholder: "Enter OTP", text: $otp, keyboardType: .numberPad).padding(.horizontal, 24)
                if let e = error { Text(e).font(.caption).foregroundColor(Color(hex: "#E10600")) }
                Button(action: {
                    Task {
                        isLoading = true; error = nil
                        let r = await ServiceLocator.shared.contactsRepository.verifyContactOtp(contactId: contactId, otpCode: otp)
                        isLoading = false
                        if case .failure(let e2) = r { error = e2.errorDescription } else { router = .main }
                    }
                }) {
                    if isLoading { ProgressView().tint(.white) }
                    else { Text("Verify Contact").font(.headline).foregroundColor(.white) }
                }
                .frame(maxWidth: .infinity).padding()
                .background(Color(hex: "#E10600")).cornerRadius(14).padding(.horizontal, 24)
                Spacer()
            }
        }
    }
}
