"""Production-ready OpenAI (or OpenAI-compatible: DeepSeek / Qwen / Moonshot / Gemini) LLM Provider.

Activate by setting:
  MOMO_LLM_PROVIDER=openai
  MOMO_OPENAI_API_KEY=<your-key>
  MOMO_OPENAI_BASE_URL=https://api.openai.com/v1  (or compatible gateway)
  MOMO_OPENAI_MODEL=gpt-4o-mini
"""

from __future__ import annotations

import json

import httpx

from app.config import settings
from app.providers.base import GeneratedStoryDraft, LLMProvider

_COVER_MAP = {
    "恐龙": "dino_adventure",
    "太空": "space_journey",
    "森林": "forest_friends",
    "海洋": "ocean_whale",
    "睡前": "bedtime_cloud",
    "成长": "growing_sprout",
    "认知": "discovery_garden",
    "冒险": "dino_adventure",
}


class OpenAILLMProvider(LLMProvider):
    provider_name = "openai"

    async def generate_story(
        self,
        *,
        child_name: str,
        age_group: str,
        theme: str,
        custom_prompt: str = "",
        narrator_role: str = "Momo 故事屋",
    ) -> GeneratedStoryDraft:
        if not settings.openai_api_key:
            raise RuntimeError("MOMO_OPENAI_API_KEY is not configured")

        system_prompt = (
            "你是 Momo 家庭陪伴 App 的专业儿童绘本作家，专门为 2～5 岁幼儿创作温暖、安全、低刺激的中文故事。\n"
            "严格要求：\n"
            "1. 禁止出现暴力、恐怖、恐吓、危险模仿行为、索取个人隐私或诱导对家长保密的内容。\n"
            "2. 明确故事是温暖的讲述，不假装成真人实时通话。\n"
            "3. 语言简短温柔、有画面感，结尾平静舒缓，适合睡前或日常收听。\n"
            "4. 仅输出 JSON 对象，包含字段：title（15字以内）, subtitle（24字以内）, content_text（260-450字，分3段）。"
        )
        user_prompt = (
            f"孩子昵称：{child_name}\n"
            f"年龄段：{age_group} 岁\n"
            f"故事主题：{theme}\n"
            f"讲述者标签：{narrator_role}\n"
            f"家长/孩子补充心愿：{custom_prompt or '无'}\n"
            "请创作一篇温柔适龄的中文故事并按 JSON 格式返回。"
        )

        async with httpx.AsyncClient(timeout=30.0) as client:
            resp = await client.post(
                f"{settings.openai_base_url.rstrip('/')}/chat/completions",
                headers={
                    "Authorization": f"Bearer {settings.openai_api_key}",
                    "Content-Type": "application/json",
                },
                json={
                    "model": settings.openai_model,
                    "response_format": {"type": "json_object"},
                    "temperature": 0.7,
                    "messages": [
                        {"role": "system", "content": system_prompt},
                        {"role": "user", "content": user_prompt},
                    ],
                },
            )
            resp.raise_for_status()
            data = resp.json()

        raw_content = data["choices"][0]["message"]["content"]
        parsed = json.loads(raw_content)
        return GeneratedStoryDraft(
            title=str(parsed.get("title", f"{child_name}的{theme}故事"))[:120],
            subtitle=str(parsed.get("subtitle", "专属定制的温柔故事"))[:200],
            category=theme,
            cover_key=_COVER_MAP.get(theme, "bedtime_cloud"),
            content_text=str(parsed.get("content_text", "")),
        )
