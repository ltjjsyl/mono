"""Child safety & compliance moderation layer (age 2-5).

Enforces:
- Theme whitelist validation
- Global prohibited terms (violence, horror, danger, secrecy induction, PII solicitation)
- Parent-configured custom blocked keywords
- AI identity transparency checks (never impersonate real-time parent calls)
"""

from __future__ import annotations

from dataclasses import dataclass

DEFAULT_ALLOWED_THEMES = {"恐龙", "太空", "森林", "海洋", "睡前", "成长", "认知", "冒险", "家庭", "动物"}

GLOBAL_FORBIDDEN_TERMS = [
    "不要告诉爸爸",
    "不要告诉妈妈",
    "保密别告诉家长",
    "鬼怪",
    "僵尸",
    "恐怖",
    "血腥",
    "杀",
    "打架",
    "自残",
    "家庭住址",
    "银行卡",
    "密码是多少",
    "真人在跟你实时通话",
    "惩罚你",
    "抓走你",
]


@dataclass
class SafetyCheckResult:
    safe: bool
    reason: str = ""
    matched_terms: list[str] | None = None


def check_story_input(
    *,
    theme: str,
    custom_prompt: str,
    allowed_themes: list[str],
    blocked_keywords: list[str],
) -> SafetyCheckResult:
    effective_whitelist = set(allowed_themes) if allowed_themes else DEFAULT_ALLOWED_THEMES
    if theme not in effective_whitelist and theme not in DEFAULT_ALLOWED_THEMES:
        return SafetyCheckResult(
            safe=False,
            reason=f"主题「{theme}」未在家长允许的主题白名单内，请在家长中心调整后重试。",
        )

    combined = f"{theme} {custom_prompt}".lower()
    hits = [t for t in GLOBAL_FORBIDDEN_TERMS if t.lower() in combined]
    custom_hits = [k.strip() for k in blocked_keywords if k.strip() and k.strip().lower() in combined]
    all_hits = hits + custom_hits
    if all_hits:
        return SafetyCheckResult(
            safe=False,
            reason="输入包含不适合 2～5 岁儿童或家长已屏蔽的词汇，请换一个温暖的主题试试。",
            matched_terms=all_hits,
        )
    return SafetyCheckResult(safe=True)


def check_story_output(*, title: str, content_text: str, blocked_keywords: list[str]) -> SafetyCheckResult:
    combined = f"{title}\n{content_text}".lower()
    hits = [t for t in GLOBAL_FORBIDDEN_TERMS if t.lower() in combined]
    custom_hits = [k.strip() for k in blocked_keywords if k.strip() and k.strip().lower() in combined]
    all_hits = hits + custom_hits
    if all_hits:
        return SafetyCheckResult(
            safe=False,
            reason="生成的故事内容未通过儿童安全审核，已自动拦截。",
            matched_terms=all_hits,
        )
    if len(content_text.strip()) < 30:
        return SafetyCheckResult(safe=False, reason="生成的故事内容过短，未通过内容质量校验。")
    return SafetyCheckResult(safe=True)
