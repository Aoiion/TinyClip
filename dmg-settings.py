# dmgbuild 配置：生成带「拖入应用程序」引导的标准 macOS 安装包
# 用法：dmgbuild -s dmg-settings.py TinyClip TinyClip-vX.Y.Z.dmg

import os

files = ['TinyClip.app']
symlinks = {'Applications': '/Applications'}

# 与 make_dmg_background.swift 中的两个虚线卡片中心对齐
icon_locations = {
    'TinyClip.app': (140, 120),
    'Applications': (500, 120),
}

background = 'DmgBackground.png'
window_rect = ((100, 100), (640, 350))
icon_size = 96
text_size = 12
label_pos = 'bottom'
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
show_icon_preview = False
default_view = 'icon-view'
format = 'UDZO'
filesystem = 'HFS+'
compression_level = 9
