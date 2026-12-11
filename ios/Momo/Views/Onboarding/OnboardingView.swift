import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState

    @State private var mode: AuthMode = .register
    @State private var email: String = "parent@momo.family"
    @State private var displayName: String = "小宇家长"
    @State private var password: String = "momo1234"
    @State private var parentPin: String = "1234"

    // Child Profile fields
    @State private var childNickname: String = "宝贝"
    @State private var ageGroup: String = "3-4"
    @State private var selectedInterests: Set<String> = ["恐龙", "太空", "森林"]

    // Mandatory Guardian Consents (P0 Compliance)
    @State private var acceptChildPrivacy: Bool = false
    @State private var acceptAIDisclosure: Bool = false
    @State private var acceptDataMinimization: Bool = false

    @State private var showServerConfig: Bool = false

    private let interestOptions = ["恐龙", "太空", "森林", "海洋", "睡前", "成长", "认知"]
    private let ageOptions = [("2-3", "2～3 岁"), ("3-4", "3～4 岁"), ("4-5", "4～5 岁")]

    enum AuthMode: String, CaseIterable {
        case register = "监护人注册"
        case login = "已有账号登录"
    }

    var body: some View {
        let theme = appState.visualTheme
        let tokens = theme.tokens

        ZStack {
            MomoThemeBackground(theme: theme)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    // Brand header
                    VStack(spacing: 10) {
                        MomoMascotHero(theme: theme, size: 92)
                        Text("Momo · 家庭语音陪伴")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(tokens.primaryText)
                        Text("让孩子随时听见爸爸妈妈的温柔声音")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(tokens.secondaryText)
                    }
                    .padding(.top, 16)

                    // Visual Theme Quick Preview Picker (A / B / C)
                    MomoCard(theme: theme, padding: 14) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("视觉风格预览（A / B / C 实时切换）", systemImage: "paintbrush.fill")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)
                                Spacer()
                            }
                            HStack(spacing: 8) {
                                ForEach(MomoVisualTheme.allCases) { candidate in
                                    Button {
                                        appState.visualTheme = candidate
                                    } label: {
                                        VStack(spacing: 4) {
                                            Text(candidate.badge)
                                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                            Text(candidate.title)
                                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        }
                                        .frame(maxWidth: .infinity, minHeight: 46)
                                        .background(
                                            theme == candidate
                                            ? tokens.accentPrimary.opacity(theme.isDarkCanvas ? 0.30 : 0.22)
                                            : Color.clear
                                        )
                                        .foregroundStyle(tokens.primaryText)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .stroke(
                                                    theme == candidate ? tokens.accentPrimary : tokens.surfaceBorder,
                                                    lineWidth: theme == candidate ? 2 : 1
                                                )
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    // Mode Switch
                    Picker("模式", selection: $mode) {
                        ForEach(AuthMode.allCases, id: \.self) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)

                    // Guardian Credentials Card
                    MomoCard(theme: theme) {
                        VStack(alignment: .leading, spacing: 14) {
                            Text(mode == .register ? "监护人账号与家长密码" : "监护人登录")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(tokens.primaryText)

                            styledField("监护人邮箱", text: $email, keyboard: .emailAddress)
                            if mode == .register {
                                styledField("监护人称呼（如：小宇爸爸）", text: $displayName)
                            }
                            styledSecureField("登录密码（至少 6 位）", text: $password)
                            if mode == .register {
                                styledField("家长门禁 PIN 码（4～8位数字）", text: $parentPin, keyboard: .numberPad)
                            }
                        }
                    }

                    if mode == .register {
                        // Child Profile Card
                        MomoCard(theme: theme) {
                            VStack(alignment: .leading, spacing: 14) {
                                Text("创建孩子档案（2～5 岁）")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)

                                styledField("孩子昵称", text: $childNickname)

                                VStack(alignment: .leading, spacing: 6) {
                                    Text("年龄段")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(tokens.secondaryText)
                                    HStack(spacing: 8) {
                                        ForEach(ageOptions, id: \.0) { code, label in
                                            Button {
                                                ageGroup = code
                                            } label: {
                                                Text(label)
                                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                                    .frame(maxWidth: .infinity, minHeight: 40)
                                                    .background(ageGroup == code ? tokens.accentPrimary : Color.clear)
                                                    .foregroundStyle(ageGroup == code ? tokens.ctaText : tokens.primaryText)
                                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                            .stroke(tokens.surfaceBorder, lineWidth: 1)
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }

                                VStack(alignment: .leading, spacing: 8) {
                                    Text("孩子喜欢的主题")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(tokens.secondaryText)
                                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 8)], spacing: 8) {
                                        ForEach(interestOptions, id: \.self) { topic in
                                            let isSelected = selectedInterests.contains(topic)
                                            Button {
                                                if isSelected {
                                                    selectedInterests.remove(topic)
                                                } else {
                                                    selectedInterests.insert(topic)
                                                }
                                            } label: {
                                                Text(topic)
                                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                                    .frame(maxWidth: .infinity, minHeight: 36)
                                                    .background(isSelected ? tokens.accentSecondary.opacity(0.32) : Color.clear)
                                                    .foregroundStyle(tokens.primaryText)
                                                    .clipShape(Capsule())
                                                    .overlay(
                                                        Capsule().stroke(
                                                            isSelected ? tokens.accentSecondary : tokens.surfaceBorder,
                                                            lineWidth: 1.5
                                                        )
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }

                        // Guardian Consent & Compliance Card
                        MomoCard(theme: theme) {
                            VStack(alignment: .leading, spacing: 12) {
                                Label("儿童隐私保护与监护人明确同意", systemImage: "lock.shield.fill")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.accentPrimary)

                                consentToggle(
                                    isOn: $acceptChildPrivacy,
                                    text: "我是孩子的法定监护人，已阅读并同意儿童个人信息最小化采集与加密保护说明。"
                                )
                                consentToggle(
                                    isOn: $acceptAIDisclosure,
                                    text: "我理解父母声音故事由授权声音模型合成，明确标注来源，不冒充实时真人通话。"
                                )
                                consentToggle(
                                    isOn: $acceptDataMinimization,
                                    text: "我知晓可随时在家长中心撤销声音授权、导出数据或一键彻底删除全部家庭记录。"
                                )
                            }
                        }
                    }

                    if let error = appState.errorBanner {
                        Text(error)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color(hex: "FF7B7B"))
                            .padding(.horizontal, 8)
                            .multilineTextAlignment(.center)
                    }

                    // Primary Submit CTA
                    MomoPrimaryButton(
                        title: appState.isLoading ? "请稍候..." : (mode == .register ? "监护人同意并开启陪伴" : "登录进入 Momo"),
                        icon: "sparkles",
                        theme: theme,
                        isDisabled: appState.isLoading || (mode == .register && !(acceptChildPrivacy && acceptAIDisclosure && acceptDataMinimization))
                    ) {
                        Task {
                            if mode == .register {
                                _ = await appState.registerGuardian(
                                    email: email,
                                    displayName: displayName,
                                    password: password,
                                    parentPin: parentPin,
                                    childNickname: childNickname,
                                    ageGroup: ageGroup,
                                    interests: Array(selectedInterests)
                                )
                            } else {
                                _ = await appState.loginGuardian(email: email, password: password)
                            }
                        }
                    }

                    // Instant Offline Demo Button + Server URL Config
                    VStack(spacing: 10) {
                        Button {
                            appState.enterOfflineDemoMode(
                                childNickname: childNickname,
                                ageGroup: ageGroup,
                                interests: Array(selectedInterests)
                            )
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "play.circle.fill")
                                Text("暂不连后端 · 立即离线演示体验")
                            }
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(tokens.primaryText)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(tokens.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .stroke(tokens.surfaceBorder, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)

                        Button {
                            showServerConfig.toggle()
                        } label: {
                            Text("后端地址：\(appState.serverURL)（点击修改）")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(tokens.secondaryText)
                        }
                        .buttonStyle(.plain)

                        if showServerConfig {
                            styledField("FastAPI 后端地址", text: $appState.serverURL, keyboard: .URL)
                                .padding(.horizontal, 4)
                        }
                    }
                    .padding(.bottom, 28)
                }
                .padding(.horizontal, 20)
            }
        }
    }

    private func styledField(_ placeholder: String, text: Binding<String>, keyboard: UIKeyboardType = .default) -> some View {
        let tokens = appState.visualTheme.tokens
        return TextField(placeholder, text: text)
            .keyboardType(keyboard)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(12)
            .background(appState.visualTheme.isDarkCanvas ? Color.white.opacity(0.10) : Color.black.opacity(0.04))
            .foregroundStyle(tokens.primaryText)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func styledSecureField(_ placeholder: String, text: Binding<String>) -> some View {
        let tokens = appState.visualTheme.tokens
        return SecureField(placeholder, text: text)
            .padding(12)
            .background(appState.visualTheme.isDarkCanvas ? Color.white.opacity(0.10) : Color.black.opacity(0.04))
            .foregroundStyle(tokens.primaryText)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func consentToggle(isOn: Binding<Bool>, text: String) -> some View {
        let tokens = appState.visualTheme.tokens
        return Button {
            isOn.wrappedValue.toggle()
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isOn.wrappedValue ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(isOn.wrappedValue ? tokens.accentPrimary : tokens.secondaryText)
                Text(text)
                    .font(.system(size: 13))
                    .foregroundStyle(tokens.primaryText)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 40)
        }
        .buttonStyle(.plain)
    }
}
