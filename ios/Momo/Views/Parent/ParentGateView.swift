import SwiftUI

/// Parental Gate enforcing adult verification before entering Parent Center, Voice Cloning, or Data Privacy settings.
struct ParentGateView: View {
    @EnvironmentObject var appState: AppState

    let onVerified: () -> Void
    let onCancel: () -> Void

    @State private var method: GateMethod = .math
    @State private var pinInput: String = ""
    @State private var factorA: Int = Int.random(in: 12...19)
    @State private var factorB: Int = Int.random(in: 3...8)
    @State private var mathAnswer: String = ""
    @State private var errorMsg: String?
    @State private var isVerifying: Bool = false

    enum GateMethod: String, CaseIterable {
        case math = "成人算术验证"
        case pin = "家长 PIN 码"
    }

    var body: some View {
        let theme = appState.visualTheme
        let tokens = theme.tokens

        NavigationStack {
            ZStack {
                MomoThemeBackground(theme: theme)

                VStack(spacing: 22) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 52))
                        .foregroundStyle(tokens.accentPrimary)
                        .padding(.top, 20)

                    VStack(spacing: 6) {
                        Text("家长验证门禁")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(tokens.primaryText)
                        Text("此区域包含声音授权、时长限制与儿童隐私管理，请由家长完成验证。")
                            .font(.system(size: 13))
                            .foregroundStyle(tokens.secondaryText)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                    }

                    Picker("验证方式", selection: $method) {
                        ForEach(GateMethod.allCases, id: \.self) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)

                    MomoCard(theme: theme) {
                        if method == .math {
                            VStack(spacing: 14) {
                                Text("请计算：\(factorA) × \(factorB) = ?")
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)

                                TextField("输入计算结果", text: $mathAnswer)
                                    .keyboardType(.numberPad)
                                    .multilineTextAlignment(.center)
                                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                                    .padding(14)
                                    .background(theme.isDarkCanvas ? Color.white.opacity(0.12) : Color.black.opacity(0.05))
                                    .foregroundStyle(tokens.primaryText)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        } else {
                            VStack(spacing: 14) {
                                Text("请输入注册时设置的家长 PIN 码")
                                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)

                                SecureField("默认示例：1234", text: $pinInput)
                                    .keyboardType(.numberPad)
                                    .multilineTextAlignment(.center)
                                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                                    .padding(14)
                                    .background(theme.isDarkCanvas ? Color.white.opacity(0.12) : Color.black.opacity(0.05))
                                    .foregroundStyle(tokens.primaryText)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        }
                    }

                    if let errorMsg {
                        Text(errorMsg)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color(hex: "FF7B7B"))
                    }

                    MomoPrimaryButton(
                        title: isVerifying ? "验证中..." : "验证并进入家长中心",
                        icon: "checkmark.shield.fill",
                        theme: theme,
                        isDisabled: isVerifying
                    ) {
                        Task { await verify() }
                    }

                    Spacer()
                }
                .padding(.horizontal, 22)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("返回儿童端", action: onCancel)
                }
            }
        }
    }

    private func verify() async {
        errorMsg = nil
        isVerifying = true
        defer { isVerifying = false }

        let ok: Bool
        if method == .math {
            guard let parsed = Int(mathAnswer.trimmingCharacters(in: .whitespaces)) else {
                errorMsg = "请输入正确的数字答案"
                return
            }
            ok = await appState.unlockParentGate(challengeA: factorA, challengeB: factorB, answer: parsed)
        } else {
            ok = await appState.unlockParentGate(pin: pinInput.trimmingCharacters(in: .whitespaces))
        }

        if ok {
            onVerified()
        } else {
            errorMsg = "验证未通过，请重试"
            factorA = Int.random(in: 12...19)
            factorB = Int.random(in: 3...8)
            mathAnswer = ""
        }
    }
}
