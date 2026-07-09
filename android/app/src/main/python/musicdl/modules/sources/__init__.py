'''initialize'''
from .qq import QQMusicClient
from .netease import NeteaseMusicClient
from .base import BaseMusicClient
from ..utils import BaseModuleBuilder


'''MusicClientBuilder'''
class MusicClientBuilder(BaseModuleBuilder):
    REGISTERED_MODULES = {
        'QQMusicClient': QQMusicClient,
        'NeteaseMusicClient': NeteaseMusicClient,
    }


'''BuildMusicClient'''
BuildMusicClient = MusicClientBuilder().build
