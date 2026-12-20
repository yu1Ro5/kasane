import SwiftUI

/// セット入力欄がフォーカスを得たときだけ、カーソルを末尾に置く。
struct WorkoutSetTextField<FocusValue: Hashable>: View {
    let title: LocalizedStringKey
    @Binding var text: String
    var focusedInput: FocusState<FocusValue?>.Binding
    let focus: FocusValue
    @State private var selection: TextSelection?

    private var isFocused: Bool { focusedInput.wrappedValue == focus }

    var body: some View {
        TextField(title, text: $text, selection: $selection, prompt: Text("0"))
            .focused(focusedInput, equals: focus)
            .overlay {
                if !isFocused {
                    // 初回タップでは、タップ位置でのカーソル配置を経由せずに編集を始める。
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selection = TextSelection(insertionPoint: text.endIndex)
                            focusedInput.wrappedValue = focus
                        }
                        .accessibilityHidden(true)
                }
            }
            .onChange(of: isFocused, initial: true) { _, isFocused in
                if isFocused {
                    selection = TextSelection(insertionPoint: text.endIndex)
                }
            }
    }
}
