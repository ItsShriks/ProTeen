import EventKit
import SwiftUI
import UIKit

/// The sheet for choosing a calendar or a reminders list, grouped by account like in Apple's own apps
struct CalendarPicker: View {
    struct Group: Identifiable {
        let id: String
        let title: String
        let calendars: [EKCalendar]
    }

    /// Stands for "ProTeen" while it doesn't exist yet
    static let newId = ""

    let type: EKEntityType
    let groups: [Group]
    let offersNew: Bool
    @State var selected: String
    let done: (String?) -> Void

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                List {
                    ForEach(groups) { group in
                        Section(group.title) {
                            ForEach(group.calendars, id: \.calendarIdentifier) { calendar in
                                row(calendar.title, id: calendar.calendarIdentifier, color: Color(cgColor: calendar.cgColor))
                            }
                        }
                    }
                    if offersNew {
                        Section {
                            row(type == .event ? "New Calendar “ProTeen”" : "New List “ProTeen”", id: Self.newId, color: nil)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .onAppear { scroll.scrollTo(selected, anchor: .center) }
            }
            .navigationTitle(type == .event ? "Choose Calendar" : "Choose List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { done(nil) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { done(selected) }
                }
            }
        }
    }

    private func row(_ title: String, id: String, color: Color?) -> some View {
        Button {
            selected = id
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            HStack(spacing: 12) {
                if let color {
                    Image(systemName: type == .event ? "circle.fill" : "list.bullet.circle.fill")
                        .font(type == .event ? .caption : .title2)
                        .foregroundStyle(color)
                } else {
                    Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(.tint)
                }
                Text(title).foregroundStyle(Color.primary)
                Spacer()
                if selected == id {
                    Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .id(id)
        .accessibilityAddTraits(selected == id ? .isSelected : [])
    }
}

/// Shows the picker as a sheet. Swiping it away counts as cancelling.
final class CalendarPickerController: UIHostingController<CalendarPicker> {
    private var finish: ((String?) -> Void)?

    init(type: EKEntityType, groups: [CalendarPicker.Group], offersNew: Bool, selected: String, finish: @escaping (String?) -> Void) {
        var close: (String?) -> Void = { _ in }
        super.init(rootView: CalendarPicker(type: type, groups: groups, offersNew: offersNew, selected: selected) { close($0) })
        self.finish = finish
        close = { [weak self] choice in
            self?.answer(choice)
            self?.dismiss(animated: true)
        }
        view.tintColor = UIColor(red: 0.18, green: 0.48, blue: 0.31, alpha: 1)
        if let sheet = sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
    }

    @MainActor required dynamic init?(coder: NSCoder) { nil }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        answer(nil)
    }

    private func answer(_ choice: String?) {
        finish?(choice)
        finish = nil
    }
}
