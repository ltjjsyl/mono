"""Initializes built-in curated stories and bedtime audio tracks with real playable WAV files."""

from __future__ import annotations

from sqlalchemy.orm import Session

from app.config import settings
from app.models import SleepTrack, Story
from app.services.audio_generator import (
    generate_lullaby_wav,
    generate_ocean_waves_wav,
    generate_rain_wav,
    generate_starry_ambient_wav,
    generate_story_bedtime_audio,
)

BUILT_IN_STORIES = [
    {
        "id": "catalog-dino-adventure",
        "title": "恐龙大冒险",
        "subtitle": "和小勇士一起探索温暖的恐龙山谷",
        "category": "恐龙",
        "age_group": "3-4",
        "cover_key": "dino_adventure",
        "role": "dad",
        "narrator_label": "爸爸的声音故事（示例）",
        "is_parent_voice_synthesized": True,
        "content_text": (
            "在远古温暖的绿色山谷里，住着一只笑眯眯的小绿龙多米。今天，多米要和小勇士一起去寻找会发光的露珠花。\n\n"
            "他们走过软软的苔藓小路，遇见了正在打盹的三角龙妈妈。多米放轻脚步，小声地说：‘嘘，别吵醒宝宝哦。’\n\n"
            "太阳慢慢落山，露珠花在月光下轻轻亮起柔和的金光。多米和小勇士挥手道别，约定明天再一起去玩。晚安，小勇士。"
        ),
    },
    {
        "id": "catalog-space-journey",
        "title": "太空奇遇记",
        "subtitle": "乘坐软软的云朵飞船拜访月亮",
        "category": "太空",
        "age_group": "3-4",
        "cover_key": "space_journey",
        "role": "mom",
        "narrator_label": "妈妈的声音故事（示例）",
        "is_parent_voice_synthesized": True,
        "content_text": (
            "夜空中，一颗爱眨眼的小星星寄来一张银色邀请函。小小宇航员穿好柔软的绒布宇航服，轻轻飘向弯弯的月亮。\n\n"
            "在月亮花园里，小兔子正在用星光烤饼干。微风吹过，空气里满是暖暖的奶香味。\n\n"
            "小飞船慢慢降落在枕边，星星们排成一排唱起安静的歌，祝宝贝今晚有个甜甜的梦。"
        ),
    },
    {
        "id": "catalog-forest-friends",
        "title": "森林小伙伴",
        "subtitle": "小松鼠和小熊互相分享松果的温暖故事",
        "category": "森林",
        "age_group": "2-3",
        "cover_key": "forest_friends",
        "role": "mom",
        "narrator_label": "Momo 故事屋（AI 讲述）",
        "is_parent_voice_synthesized": False,
        "content_text": (
            "清晨的森林洒满暖洋洋的金色阳光。小松鼠抱着一颗大松果，看见小熊正坐在树桩上发呆。\n\n"
            "小松鼠轻轻跑过去说：‘我们一起分享吧！’小熊开心地笑了，还送给小松鼠一朵香喷喷的小野花。\n\n"
            "原来和朋友一起分享，快乐会变成两倍大。森林渐渐安静下来，小伙伴都准备安心休息啦。"
        ),
    },
    {
        "id": "catalog-bedtime-moon",
        "title": "月亮枕头的晚安歌",
        "subtitle": "把一天的小烦恼交给软软的白云",
        "category": "睡前",
        "age_group": "2-3",
        "cover_key": "bedtime_cloud",
        "role": "mom",
        "narrator_label": "妈妈的声音故事（示例）",
        "is_parent_voice_synthesized": True,
        "content_text": (
            "夜深啦，小窗帘轻轻晃动。弯弯的月亮像一个蓬松的大枕头，稳稳托着疲惫的小云朵。\n\n"
            "小鸟回到了温暖的巢里，小鱼在水草间闭上了眼睛，屋子里只剩下温柔的呼吸声。\n\n"
            "宝贝，盖好小被子，爸爸妈妈一直爱着你。晚安，祝你好梦。"
        ),
    },
    {
        "id": "catalog-growing-brave",
        "title": "勇敢刷牙的小河马",
        "subtitle": "养成睡前好习惯的轻松成长故事",
        "category": "成长",
        "age_group": "3-4",
        "cover_key": "growing_sprout",
        "role": "dad",
        "narrator_label": "Momo 故事屋（AI 讲述）",
        "is_parent_voice_synthesized": False,
        "content_text": (
            "小河马嘟嘟张开大嘴巴，拿出草莓味的软毛小牙刷。上刷刷，下刷刷，泡泡像白云一样跳起舞来。\n\n"
            "漱完口，嘟嘟对着镜子露出亮晶晶的小白牙，开心地说：‘牙齿干净了，可以去听睡前故事啦！’"
        ),
    },
    {
        "id": "catalog-ocean-colors",
        "title": "海底颜色捉迷藏",
        "subtitle": "认识海星、珊瑚与温柔的海浪声音",
        "category": "认知",
        "age_group": "4-5",
        "cover_key": "ocean_whale",
        "role": "family",
        "narrator_label": "Momo 故事屋（AI 讲述）",
        "is_parent_voice_synthesized": False,
        "content_text": (
            "清澈的海水里住着橘色的海星、淡紫色的珊瑚和蓝色的小鲸鱼。它们在温柔的水流里玩起了安静的捉迷藏。\n\n"
            "太阳公公打了个哈欠，海面泛起柔和的晚霞，所有海底朋友都慢慢安静下来，准备睡觉啦。"
        ),
    },
]

BUILT_IN_SLEEP_TRACKS = [
    {
        "id": "sleep-bedtime-whisper",
        "title": "晚安故事 · 云朵摇篮",
        "subtitle": "舒缓低频睡前陪伴 · 5-10 分钟",
        "track_type": "bedtime_story",
        "icon_key": "moon_story",
        "relpath": "sleep/bedtime_whisper.wav",
        "gen": "lullaby",
        "sort_order": 1,
    },
    {
        "id": "sleep-lullaby-stars",
        "title": "原创摇篮曲 · 小星星入梦",
        "subtitle": "轻柔八音盒旋律 · 渐弱护耳",
        "track_type": "lullaby",
        "icon_key": "music_note",
        "relpath": "sleep/lullaby_stars.wav",
        "gen": "lullaby",
        "sort_order": 2,
    },
    {
        "id": "sleep-whitenoise-ocean",
        "title": "白噪音 · 温柔海浪声",
        "subtitle": "舒缓周期海浪 · 帮助安定情绪",
        "track_type": "white_noise",
        "icon_key": "ocean_wave",
        "relpath": "sleep/ocean_waves.wav",
        "gen": "ocean",
        "sort_order": 3,
    },
    {
        "id": "sleep-whitenoise-rain",
        "title": "白噪音 · 窗外细雨声",
        "subtitle": "轻柔雨滴白噪音 · 降低环境干扰",
        "track_type": "white_noise",
        "icon_key": "rain_cloud",
        "relpath": "sleep/gentle_rain.wav",
        "gen": "rain",
        "sort_order": 4,
    },
    {
        "id": "sleep-ambient-starry",
        "title": "星空轻音乐",
        "subtitle": "温暖低刺激睡前氛围音",
        "track_type": "ambient_music",
        "icon_key": "sparkle_stars",
        "relpath": "sleep/starry_ambient.wav",
        "gen": "starry",
        "sort_order": 5,
    },
]


def ensure_seed_data(db: Session) -> None:
    storage = settings.storage_path

    # Seed curated stories
    for item in BUILT_IN_STORIES:
        relpath = f"catalog/{item['id']}.wav"
        abs_path = storage / relpath
        duration = generate_story_bedtime_audio(abs_path, role=item["role"], seed_text=item["content_text"])

        existing = db.get(Story, item["id"])
        if existing is None:
            db.add(
                Story(
                    id=item["id"],
                    guardian_id=None,
                    title=item["title"],
                    subtitle=item["subtitle"],
                    category=item["category"],
                    age_group=item["age_group"],
                    cover_key=item["cover_key"],
                    content_text=item["content_text"],
                    narrator_label=item["narrator_label"],
                    is_parent_voice_synthesized=item["is_parent_voice_synthesized"],
                    ai_disclosure_note=(
                        "本音频为家长声音故事示例（AI 合成），非实时真人通话"
                        if item["is_parent_voice_synthesized"]
                        else "本音频由 Momo 故事屋 AI 讲述"
                    ),
                    audio_path=relpath,
                    duration_sec=duration,
                )
            )

    # Seed bedtime sleep tracks
    for track in BUILT_IN_SLEEP_TRACKS:
        abs_path = storage / track["relpath"]
        gen_type = track["gen"]
        if gen_type == "ocean":
            duration = generate_ocean_waves_wav(abs_path, duration_sec=20)
        elif gen_type == "rain":
            duration = generate_rain_wav(abs_path, duration_sec=20)
        elif gen_type == "starry":
            duration = generate_starry_ambient_wav(abs_path, duration_sec=20)
        else:
            duration = generate_lullaby_wav(abs_path, duration_sec=20)

        existing = db.get(SleepTrack, track["id"])
        if existing is None:
            db.add(
                SleepTrack(
                    id=track["id"],
                    title=track["title"],
                    subtitle=track["subtitle"],
                    track_type=track["track_type"],
                    icon_key=track["icon_key"],
                    audio_path=track["relpath"],
                    duration_sec=duration,
                    sort_order=track["sort_order"],
                )
            )

    db.commit()
