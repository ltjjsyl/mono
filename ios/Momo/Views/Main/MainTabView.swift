import SwiftUI

enum MomoTab: Int, Hashable {
    case home = 0
    case stories = 1
    case sleep = 2
    case parent = 3
}

struct MainTabView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab: MomoTab = .home
    @State private var pendingParentGate: Bool = false
    @State private var activeStoryForPlayer: Story?

    var body: some View {
        ZStack {
            TabView(selection: tabSelectionBinding) {
                HomeView(
                    onOpenStories: { selectedTab = .stories },
                    onOpenSleep: { selectedTab = .sleep },
                    onPlayStory: { story in activeStoryForPlayer = story }
                )
                .tabItem {
                    Label("首页", systemImage: "house.fill")
                }
                .tag(MomoTab.home)

                StoryLibraryView(onPlayStory: { story in activeStoryForPlayer = story })
                    .tabItem {
                        Label("故事", systemImage: "book.fill")
                    }
                    .tag(MomoTab.stories)

                BedtimeSpaceView()
                    .tabItem {
                        Label("哄睡", systemImage: "moon.stars.fill")
                    }
                    .tag(MomoTab.sleep)

                ParentCenterView()
                    .tabItem {
                        Label("我的", systemImage: "person.crop.circle.fill")
                    }
                    .tag(MomoTab.parent)
            }
            .tint(appState.visualTheme.tokens.accentPrimary)

            // Usage limit / outside allowed hours gentle rest overlay (only on child-facing tabs)
            if selectedTab != .parent, let usage = appState.usageStatus, !usage.canPlay {
                RestGuardOverlay(reason: usage.blockReason ?? "小星星去休息啦，明天再继续听故事吧。") {
                    pendingParentGate = true
                }
            }
        }
        .sheet(isPresented: $pendingParentGate) {
            ParentGateView {
                pendingParentGate = false
                selectedTab = .parent
            } onCancel: {
                pendingParentGate = false
            }
            .environmentObject(appState)
        }
        .fullScreenCover(item: $activeStoryForPlayer) { story in
            StoryPlayerView(story: story)
                .environmentObject(appState)
                .environmentObject(appState.audioPlayer)
        }
    }

    /// Intercepts tapping "我的" (Parent Center) to enforce the Parental Gate (P0 requirement).
    private var tabSelectionBinding: Binding<MomoTab> {
        Binding(
            get: { selectedTab },
            set: { newValue in
                if newValue == .parent && appState.controls.requireParentGate && !appState.isParentGateUnlocked {
                    pendingParentGate = true
                } else {
                    selectedTab = newValue
                }
            }
        )
    }
}

private struct RestGuardOverlay: View {
    let reason: String
    let onParentUnlock: () -> Void

    var body: some View {
        ZStack {
            Color(hex: "12163B").opacity(0.95).ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "moon.zzz.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(Color(hex: "F9C74F"))
                Text("小星星去睡觉啦")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(reason)
                    .font(.system(size: 15, design: .rounded))
                    .foregroundStyle(Color(hex: "D3CEEE"))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                Button("家长验证进入设置", action: onParentUnlock)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(hex: "F9C74F"))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.12))
                    .clipShape(Capsule())
            }
        }
    }
}
