from __future__ import annotations

from pathlib import Path

from app.providers.base import (
    GeneratedStoryDraft,
    LLMProvider,
    SynthesizedAudioArtifact,
    VoiceCloneTTSProvider,
    VoiceModelArtifact,
)
from app.services.audio_generator import generate_story_bedtime_audio, generate_voice_preview_audio

_THEME_TEMPLATES: dict[str, dict[str, str]] = {
    "恐龙": {
        "cover_key": "dino_adventure",
        "title": "{child}与小绿龙的星光散步",
        "subtitle": "温柔的恐龙朋友陪你探索山谷",
        "body": (
            "很久很久以前，在一片软绵绵的云朵山谷里，住着一只爱笑的小绿龙泡泡。"
            "今天晚上，{narrator}要给{child}讲一个关于泡泡和星星的故事。\n\n"
            "泡泡最喜欢在傍晚数着树叶上的小露珠。{custom_line}"
            "它轻轻迈着胖乎乎的脚丫，听见草丛里传来沙沙的声音，原来是一只迷路的小萤火虫。"
            "泡泡温柔地低下头，用鼻尖吹出一阵暖暖的风，帮小萤火虫点亮了回家的路。\n\n"
            "月亮慢慢爬上山坡，小绿龙打了一个长长的哈欠，盖上柔软的树叶被子。"
            "它悄悄对{child}说：‘晚安呀，好朋友，明天我们再一起去发现新的奇妙世界吧。’"
        ),
    },
    "太空": {
        "cover_key": "space_journey",
        "title": "{child}的棉花糖飞船",
        "subtitle": "飞向暖暖的月亮与微笑小星星",
        "body": (
            "夜空像一条深蓝色的丝绒毯子，上面洒满了闪闪发光的小星星。"
            "今晚，{narrator}带着{child}坐上一艘软乎乎的棉花糖小飞船。\n\n"
            "飞船发出轻轻的呼噜声，稳稳地飘向弯弯的月亮。{custom_line}"
            "月亮姐姐递来一杯温温的星光牛奶，周围的小行星排成圆圈，唱起轻柔的摇篮曲。\n\n"
            "小飞船慢慢降落在云朵港湾，窗外的星星一眨一眨地眨着眼。"
            "它们轻声祝{child}做一个甜甜的、暖暖的好梦，晚安。"
        ),
    },
    "森林": {
        "cover_key": "forest_friends",
        "title": "森林小狐狸的晚安灯笼",
        "subtitle": "和森林小伙伴一起安静准备入睡",
        "body": (
            "在安静的迷雾森林里，住着一只毛茸茸的小橘狐狸。{narrator}轻轻翻开绘本，给{child}讲起今晚的森林故事。\n\n"
            "太阳落山后，小狐狸提着一盏暖黄色的小灯笼，去向朋友们道晚安。{custom_line}"
            "它先向树洞里的小松鼠挥挥手，又帮小刺猬掖好松针小被子，大家都在微风里露出了甜甜的笑容。\n\n"
            "小狐狸回到温暖的小木屋，吹灭灯笼，只留下一束柔和的月光照在床边。"
            "森林安静下来了，{child}也可以安心地闭上眼睛，进入甜美的梦乡。"
        ),
    },
    "海洋": {
        "cover_key": "ocean_whale",
        "title": "小蓝鲸的泡泡摇篮",
        "subtitle": "在温柔海浪声里慢慢飘进梦乡",
        "body": (
            "在清澈湛蓝的大海深处，有一只喜欢吹彩色泡泡的小蓝鲸。今晚，{narrator}陪着{child}一起听大海的悄悄话。\n\n"
            "海浪轻轻地拍打着沙滩，哗啦——哗啦——就像一首温柔的歌。{custom_line}"
            "小蓝鲸吹出一个大大的、亮晶晶的泡泡，把海星、小海马和{child}的好心情都轻轻托在海面上。\n\n"
            "夜风拂过海面，小蓝鲸慢慢潜回安静的珊瑚摇篮，随着海浪轻轻摇晃。晚安呀，亲爱的{child}。"
        ),
    },
    "睡前": {
        "cover_key": "bedtime_cloud",
        "title": "云朵枕头上的晚安星",
        "subtitle": "把一天的快乐折成星星放进枕边",
        "body": (
            "天黑啦，小星星们换上了软软的睡衣。{narrator}轻轻坐在床边，给{child}讲一个暖暖的睡前故事。\n\n"
            "有一颗名叫 Momo 的小星星，每晚都会收集小朋友白天的开心瞬间。{custom_line}"
            "它把笑声叠成蓬松的云朵枕头，把温暖的拥抱织成柔柔的棉被，轻轻盖在每个宝贝身上。\n\n"
            "呼吸慢慢变轻，眼皮慢慢合上，今晚有温柔的声音陪着你。晚安，{child}。"
        ),
    },
    "成长": {
        "cover_key": "growing_sprout",
        "title": "勇敢小兔子的第一颗纽扣",
        "subtitle": "学会照顾自己与分享的小故事",
        "body": (
            "清晨的阳光洒在草地上，小兔子豆豆正认真地练习自己扣外套纽扣。{narrator}把这段小故事讲给{child}听。\n\n"
            "第一下没有扣好，豆豆深吸一口气，没有着急，也没有生气。{custom_line}"
            "它慢慢试了第二次，咔哒一声，小小的圆纽扣稳稳扣好啦！豆豆开心地转了个圈，还帮小熊整理了围巾。\n\n"
            "原来慢慢来、勇敢试一试，就能变得越来越棒。{child}今天也做得很棒，好好休息吧。"
        ),
    },
    "认知": {
        "cover_key": "discovery_garden",
        "title": "彩虹花园里的颜色捉迷藏",
        "subtitle": "认识温柔色彩与大自然的声音",
        "body": (
            "雨后的花园里出现了一道弯弯的彩虹。{narrator}邀请{child}一起去认识花园里的颜色朋友。\n\n"
            "红色藏在甜甜的小草莓上，黄色是晒太阳的小鸭子，蓝色是头顶干干净净的天空。{custom_line}"
            "每找到一种颜色，微风就会送来一阵清新的花香，大家手拉手跳起慢悠悠的圆圈舞。\n\n"
            "傍晚时分，所有颜色都披上了温柔的暮色外衣，轻轻向{child}挥手道晚安。"
        ),
    },
}


class MockLLMProvider(LLMProvider):
    """Deterministic, child-safe local story generator for zero-API-key MVP runs."""

    provider_name = "mock"

    async def generate_story(
        self,
        *,
        child_name: str,
        age_group: str,
        theme: str,
        custom_prompt: str = "",
        narrator_role: str = "Momo 故事屋",
    ) -> GeneratedStoryDraft:
        template = _THEME_TEMPLATES.get(theme, _THEME_TEMPLATES["睡前"])
        custom_line = ""
        if custom_prompt.strip():
            custom_line = f"今天的小愿望是‘{custom_prompt.strip()}’，故事里的好朋友也听见啦。"

        # Adjust pacing subtly for 2-3 vs 4-5 year olds
        closing_note = (
            "\n\n（适龄节奏：2～3 岁舒缓重复版）轻轻吸气，慢慢呼气，晚安，晚安。"
            if age_group == "2-3"
            else ""
        )

        body = (
            template["body"].format(
                child=child_name,
                narrator=narrator_role,
                custom_line=custom_line,
            )
            + closing_note
        )
        return GeneratedStoryDraft(
            title=template["title"].format(child=child_name),
            subtitle=template["subtitle"],
            category=theme if theme in _THEME_TEMPLATES else "睡前",
            cover_key=template["cover_key"],
            content_text=body,
        )


class MockVoiceCloneTTSProvider(VoiceCloneTTSProvider):
    """Generates real playable soothing WAV audio files locally with distinct tonal profiles
    for dad / mom / family / default narrator, enabling full end-to-end iOS AVPlayer playback
    without external API keys.
    """

    provider_name = "mock"

    async def enroll_voice(
        self,
        *,
        voice_id: str,
        display_name: str,
        sample_audio_file: Path,
        output_dir: Path,
    ) -> VoiceModelArtifact:
        preview_dir = output_dir / "voice_previews"
        preview_dir.mkdir(parents=True, exist_ok=True)
        filename = f"preview_{voice_id}.wav"
        target_path = preview_dir / filename

        role = "dad" if "爸" in display_name else ("mom" if "妈" in display_name else "family")
        generate_voice_preview_audio(target_path, role=role)
        return VoiceModelArtifact(
            provider_name=self.provider_name,
            provider_voice_id=f"mock-voice-{voice_id[:8]}",
            preview_audio_relpath=f"voice_previews/{filename}",
        )

    async def synthesize_story(
        self,
        *,
        story_id: str,
        text: str,
        provider_voice_id: str | None,
        role: str,
        output_dir: Path,
    ) -> SynthesizedAudioArtifact:
        stories_dir = output_dir / "stories"
        stories_dir.mkdir(parents=True, exist_ok=True)
        filename = f"story_{story_id}.wav"
        target_path = stories_dir / filename

        # Generate a pleasant ~24s musical storytelling track (fast to build, real WAV for AVPlayer)
        duration_sec = generate_story_bedtime_audio(target_path, role=role, seed_text=text)
        return SynthesizedAudioArtifact(
            audio_relpath=f"stories/{filename}",
            duration_sec=duration_sec,
        )

    async def delete_voice(self, *, provider_voice_id: str) -> None:
        # Local mock has no remote voice artifact to delete; local files are removed by the router.
        return None
