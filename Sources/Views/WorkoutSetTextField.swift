import SwiftUI

/// セット入力欄がフォーカスを得たときだけ、カーソルを末尾に置く。
struct WorkoutSetTextField<FocusValue: Hashable>: View {
    let title: LocalizedStringKey
    @Binding var text: String
    var focusedInput: FocusState<FocusValue?>.Binding
    let focus: FocusValue
    @State private var selection: TextSelection?

    var body: some View {
        TextField(title, text: $text, selection: $selection, prompt: Text("0"))
            .focused(focusedInput, equals: focus)
            .onChange(of: focusedInput.wrappedValue == focus, initial: true) { _, isFocused in
                if isFocused {
                    selection = TextSelection(insertionPoint: text.endIndex)
                }
            }
    }
}
