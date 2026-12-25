import SwiftUI

struct WelcomeView: View {
    let choose: () -> Void
    let samples: () -> Void

    var body: some View {
        HStack(spacing: 46) {
            ZStack {
                ForEach(0..<4) { i in
                    RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(Color(white: 0.21 + Double(i) * 0.12), lineWidth: 1.5)
                        .background(Ink.base, in: RoundedRectangle(cornerRadius: 9))
                        .frame(width: 155, height: 112)
                        .rotationEffect(.degrees(Double(i - 3) * 8))
                        .offset(x: CGFloat(i - 3) * 9, y: CGFloat(3 - i) * 10)
                }
                FrameMark().frame(width: 43, height: 43)
            }.frame(width: 222, height: 215).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 15) {
                Text("Screenshot inbox").font(.system(size: 44, weight: .semibold)).tracking(-2)
                Text("Choose the folder where you save screenshots. New images appear here as you work.")
                    .foregroundStyle(Ink.secondary).font(.system(size: 16)).frame(maxWidth: 330, alignment: .leading)
                HStack(spacing: 17) {
                    Button(action: choose) {
                        Label("Choose folder…", systemImage: "folder").padding(.horizontal, 3)
                    }.controlSize(.large).buttonStyle(PrimaryAction())
                    Button("Try sample inbox", action: samples).buttonStyle(.borderless)
                }.padding(.top, 6)
            }
        }.padding(32).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
