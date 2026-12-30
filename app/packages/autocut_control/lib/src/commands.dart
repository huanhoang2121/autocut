// Edit commands offered on the channel. They are the engine's own commands
// (engine-api.md 6.3) with times in seconds; the app converts and adds the
// probe of media files. `commands_test.dart` runs every example against the
// engine, so an entry that does not match it fails there.

import 'dart:math' as math;

import 'protocol.dart';
import 'schema.dart';
import 'time_units.dart';

/// What a command needs.
enum Permission {
  read,
  edit,

  /// The user answers a dialog in the app.
  confirm,
}

class CommandSpec {
  const CommandSpec({
    required this.name,
    required this.label,
    required this.feature,
    required this.description,
    required this.params,
    required this.returns,
    required this.errors,
    required this.example,
    this.permission = Permission.edit,
    this.permissionNote,
  });

  final String name;

  /// Vietnamese label of the undo step.
  final String label;
  final String feature;
  final String description;

  /// JSON Schema of the parameters, without `cmd`.
  final Json params;
  final String returns;
  final List<String> errors;
  final Json example;
  final Permission permission;

  /// When the permission depends on the parameters.
  final String? permissionNote;

  Json toJson() => {
    'name': name,
    'description': description,
    'feature': feature,
    'permission': permission.name,
    'permissionNote': ?permissionNote,
    'params': params,
    'returns': returns,
    'errors': errors,
    'example': {'cmd': name, ...example},
  };
}

Json _rect(String description, {bool free = false}) => object(
  {
    'x': number('Left.', min: free ? null : 0, max: free ? null : 1),
    'y': number('Top.', min: free ? null : 0, max: free ? null : 1),
    'w': number('Width.', min: 0, max: free ? null : 1),
    'h': number('Height.', min: 0, max: free ? null : 1),
  },
  required: ['x', 'y', 'w', 'h'],
  description: description,
);

final _clipId = str('Clip id, e.g. "c_12".');
final _clipIds = listOf(str('Clip id.'), 'Clip ids, without repeats.', min: 1);
final _mediaId = str('Media id from the project media pool, e.g. "m_3".');
final _trackId = str(
  'Track id. The main track is "t_main". Default: a fitting track.',
);
final _trackType = str(
  'Kind of track to use when no trackId is given.',
  oneOf: ['main', 'overlay', 'audio'],
);

final _subclipId = str('Child clip id, e.g. "s_1".');
final _subclipTitle = str(
  'Title for the list and file names; null = follows the title on the '
  'picture.',
  nullable: true,
);

final Json _font = object(
  {
    'family': str('Family name, e.g. "Texturina" or "Be Vietnam Pro".'),
    'weight': integer('100-900.', min: 1, max: 1000),
    'italic': boolean('Default false.'),
    'source': str(
      'bundled = shipped with the app (default), system = installed here.',
      oneOf: ['bundled', 'system'],
    ),
    'path': str('System fonts: font file path.'),
    'faceIndex': integer('System fonts: face in the file.', min: 0),
    'postscriptName': str('System fonts: PostScript name.'),
  },
  required: ['family', 'weight'],
  nullable: true,
  description: 'null = font of the preset.',
);

final Json _words = listOf(
  object(
    {
      'text': str('One word.'),
      'startSec': number('From the start of the clip.', min: 0),
      'endSec': number('From the start of the clip.', min: 0),
    },
    required: ['text', 'startSec', 'endSec'],
  ),
  'Timed words, for karaoke captions. Use instead of content.',
  min: 1,
);

Json _motion(String side) => object(
  {
    'kind': str('Kind of motion.', oneOf: ['fade', 'slide', 'zoom', 'type']),
    'dir': str(
      'slide only: where the text travels to. Default up.',
      oneOf: ['up', 'down', 'left', 'right'],
    ),
    'durationSec': number(
      'In steps of 0.05. Default: the one it has for the same kind, else 0.3, '
      'or 1 for type.',
      min: 0.1,
      max: 2,
    ),
  },
  required: ['kind'],
  nullable: true,
  description: '$side null = none; left out = unchanged.',
);

/// How a muted part sounds, without its count and label.
final Map<String, Json> muteStyleFields = {
  'mode': str(
    'sound = replace by a sound (default), mute = silence, reduce = lower.',
    oneOf: ['sound', 'mute', 'reduce'],
  ),
  'sound': str(
    'Replacement sound. Default "piu".',
    oneOf: ['piu', 'horn', 'duck', 'boing', 'beep'],
  ),
  'levelDb': number(
    'Peak of the replacement sound, -40 to -6 dBFS. Default -18.',
    min: -40,
    max: -6,
  ),
  'percent': number('Volume left with reduce. Default 10.', min: 0, max: 50),
};

final Map<String, Json> _musicRegion = {
  'purpose': str(
    'word = something said (default); music = copyrighted music: at least '
    '0.5 s, mode mute (default) or reduce, with fades.',
    oneOf: ['word', 'music'],
  ),
  'fadeSec': number(
    'Music only: fades of the clip before and after the region, in steps of '
    '0.05. Default 0.3.',
    min: 0,
    max: 2,
  ),
};

final _regionId = str('Region id from muteRegions.');

final Map<String, Json> _muteStyle = {
  ...muteStyleFields,
  'count': integer(
    'Syllables = sounds played, evenly spread.',
    min: 1,
    max: 10,
  ),
  'label': str('What was said, for the list.'),
};

final _pointId = str('Point id, from volumeKeyframes (detail: full).');

const _sceneKinds = [
  'speech',
  'broll',
  'timelapse',
  'teaser',
  'montage',
  'magic',
  'film',
];

final _regionTimes = {
  'startSec': number('Start on the timeline.', min: 0),
  'endSec': number('End on the timeline.', min: 0),
};

final _regionRefs = listOf(
  object(
    {'clipId': _clipId, 'regionId': str('Region id from muteRegions.')},
    required: ['clipId', 'regionId'],
  ),
  'Regions to change.',
  min: 1,
);

final _preset = str(
  'hl_yellow_v1 = highlight title (max 2 lines, yellow strip), '
  'hl_sub_karaoke_v1 = karaoke caption (needs words).',
  oneOf: ['hl_yellow_v1', 'hl_sub_karaoke_v1'],
);

final Map<String, Json> _insert = {
  'mediaId': _mediaId,
  'trackId': _trackId,
  'trackType': _trackType,
  'atSec': number(
    'Timeline position. On the main track the clip goes to the nearest clip '
    'boundary and the rest shifts. Default: the end.',
    min: 0,
  ),
  'kind': str(
    'audio = only the sound of a video, on an audio track.',
    oneOf: ['auto', 'audio'],
  ),
  'srcInSec': number('Start inside the source file. Default 0.', min: 0),
  'srcOutSec': number('End inside the source. Default: its end.', min: 0),
  'durationSec': number('Images only. Default 3.', min: 0),
};

/// Catalogue, in reading order.
final List<CommandSpec> controlCommands = [
  CommandSpec(
    name: 'clip.insert',
    label: 'Chèn clip',
    feature: 'F-005',
    description:
        'Put a media file (or a range of it) on the timeline as a clip.',
    params: object(_insert, required: ['mediaId']),
    returns: 'clipId, trackId, created[]',
    errors: [
      'media_not_found',
      'track_not_found',
      'track_type_mismatch',
      'clip_too_short',
      'no_audio',
      'track_limit',
    ],
    example: {'mediaId': 'm_1', 'srcInSec': 12.5, 'srcOutSec': 30},
  ),
  CommandSpec(
    name: 'clip.insert_many',
    label: 'Chèn nhiều clip',
    feature: 'F-002',
    description: 'Insert several clips one after another, in the given order.',
    params: object(
      {
        'items': listOf(
          object(_insert, required: ['mediaId']),
          'Same fields as clip.insert.',
          min: 1,
        ),
        'atSec': number('Position of the first clip.', min: 0),
        'trackId': _trackId,
        'trackType': _trackType,
      },
      required: ['items'],
    ),
    returns: 'created[] in order',
    errors: ['media_not_found', 'clip_too_short', 'track_type_mismatch'],
    example: {
      'items': [
        {'mediaId': 'm_1', 'srcInSec': 0, 'srcOutSec': 5},
        {'mediaId': 'm_1', 'srcInSec': 20, 'srcOutSec': 28},
      ],
    },
  ),
  CommandSpec(
    name: 'clip.split',
    label: 'Cắt clip',
    feature: 'F-008',
    description:
        'Split a clip in two at a timeline position. The left part keeps the '
        'id. Without clipId: the main-track clip at that position.',
    params: object(
      {'clipId': _clipId, 'atSec': number('Timeline position.', min: 0)},
      required: ['atSec'],
    ),
    returns: 'leftId, rightId, created[]; changed:false exactly on an edge',
    errors: ['clip_not_found', 'outside_clip', 'clip_too_short'],
    example: {'atSec': 3},
  ),
  CommandSpec(
    name: 'clip.trim',
    label: 'Chỉnh mép clip',
    feature: 'F-008',
    description:
        'Move one edge of a clip. edge=start: a positive delta shortens. '
        'edge=end: a positive delta lengthens, a negative one shortens. On '
        'the main track the following clips close up.',
    params: object(
      {
        'clipId': _clipId,
        'edge': str('Which edge.', oneOf: ['start', 'end']),
        'deltaSec': number('How far to move the edge.'),
      },
      required: ['clipId', 'edge', 'deltaSec'],
    ),
    returns:
        'appliedDeltaSec, durationSec, clamped (null, source_start, '
        'source_end, min_duration, max_duration, neighbor, timeline_start)',
    errors: ['clip_not_found'],
    example: {'clipId': 'c_1', 'edge': 'start', 'deltaSec': 0.5},
  ),
  CommandSpec(
    name: 'clip.delete',
    label: 'Xoá clip',
    feature: 'F-008',
    description:
        'Remove clips. The main track closes the gap, other tracks keep it.',
    params: object({'clipIds': _clipIds}, required: ['clipIds']),
    returns: 'removed[]',
    errors: ['clip_not_found'],
    example: {
      'clipIds': ['c_1'],
    },
    permissionNote:
        'confirm when one call removes 10 clips or more, or more than 30% of '
        'the timeline duration',
  ),
  CommandSpec(
    name: 'clip.move',
    label: 'Di chuyển clip',
    feature: 'F-005',
    description:
        'Move a clip in time and/or to another track. On the main track it '
        'goes to the nearest clip boundary.',
    params: object(
      {
        'clipId': _clipId,
        'toTrackId': _trackId,
        'atSec': number('Wanted start.', min: 0),
      },
      required: ['clipId', 'atSec'],
    ),
    returns: 'clipId, trackId, startSec',
    errors: [
      'clip_not_found',
      'track_not_found',
      'track_type_mismatch',
      'track_limit',
    ],
    example: {'clipId': 'c_1', 'atSec': 10},
  ),
  CommandSpec(
    name: 'clip.move_many',
    label: 'Di chuyển nhiều clip',
    feature: 'F-005',
    description: 'Shift several clips together, keeping their distances.',
    params: object(
      {
        'clipIds': _clipIds,
        'deltaSec': number('Shift in time.'),
        'trackDelta': integer('Shift among tracks of the same kind.'),
      },
      required: ['clipIds', 'deltaSec'],
    ),
    returns: 'appliedDeltaSec, clips[]',
    errors: ['clip_not_found', 'track_limit'],
    example: {
      'clipIds': ['c_1'],
      'deltaSec': 1.5,
    },
  ),
  CommandSpec(
    name: 'clip.duplicate',
    label: 'Nhân đôi clip',
    feature: 'F-008',
    description: 'Copy a clip right after itself.',
    params: object({'clipId': _clipId}, required: ['clipId']),
    returns: 'clipId of the copy, trackId, startSec',
    errors: ['clip_not_found', 'track_limit'],
    example: {'clipId': 'c_1'},
  ),
  CommandSpec(
    name: 'clip.set_transform',
    label: 'Đổi vị trí, cỡ hình',
    feature: 'F-013',
    description:
        'Position, zoom, rotation and flip of picture clips. Fields left out '
        'stay as they are. scale 1 = 100%; x/y are fractions of the canvas, '
        '0,0 = centre.',
    params: object(
      {
        'clipIds': _clipIds,
        'x': number('Horizontal offset.', min: -10, max: 10),
        'y': number('Vertical offset, down is positive.', min: -10, max: 10),
        'scale': number('0.1-5.', min: 0.1, max: 5),
        'rotationDeg': number('Clockwise.', min: -360, max: 360),
        'flipH': boolean('Mirror left-right.'),
        'flipV': boolean('Mirror up-down.'),
      },
      required: ['clipIds'],
    ),
    returns: 'changed',
    errors: ['clip_not_found', 'not_visual', 'scale_out_of_range'],
    example: {
      'clipIds': ['c_1'],
      'scale': 1.15,
    },
  ),
  CommandSpec(
    name: 'clip.reset_transform',
    label: 'Đặt lại hình',
    feature: 'F-013',
    description: 'Centre, 100%, no rotation, flip or crop. Keeps fit/fill.',
    params: object({'clipIds': _clipIds}, required: ['clipIds']),
    returns: 'changed',
    errors: ['clip_not_found', 'not_visual'],
    example: {
      'clipIds': ['c_1'],
    },
  ),
  CommandSpec(
    name: 'clip.set_crop',
    label: 'Cắt khung hình',
    feature: 'F-013',
    description:
        'Crop to a rectangle given in fractions of the source picture; null '
        'removes the crop.',
    params: object(
      {
        'clipId': _clipId,
        'rect': object(
          {
            'x': number('Left.', min: 0, max: 1),
            'y': number('Top.', min: 0, max: 1),
            'w': number('Width, at least 0.05.', min: 0, max: 1),
            'h': number('Height, at least 0.05.', min: 0, max: 1),
          },
          required: ['x', 'y', 'w', 'h'],
          nullable: true,
        ),
      },
      required: ['clipId', 'rect'],
    ),
    returns: 'changed',
    errors: [
      'clip_not_found',
      'not_visual',
      'crop_out_of_range',
      'crop_too_small',
    ],
    example: {
      'clipId': 'c_1',
      'rect': {'x': 0.1, 'y': 0, 'w': 0.8, 'h': 1},
    },
  ),
  CommandSpec(
    name: 'clip.set_fit',
    label: 'Đổi kiểu vừa khung',
    feature: 'F-003',
    description: 'fit = whole picture with bars, fill = fill the canvas.',
    params: object(
      {
        'clipIds': _clipIds,
        'fit': str('Mode.', oneOf: ['fit', 'fill']),
      },
      required: ['clipIds', 'fit'],
    ),
    returns: 'changed',
    errors: ['clip_not_found', 'not_visual'],
    example: {
      'clipIds': ['c_1'],
      'fit': 'fill',
    },
  ),
  CommandSpec(
    name: 'clip.apply_transform_to_track',
    label: 'Áp hình cho cả track',
    feature: 'F-013',
    description:
        'Copy position, zoom, rotation and flip (not the crop) of a clip to '
        'all picture clips of its track.',
    params: object({'fromClipId': _clipId}, required: ['fromClipId']),
    returns: 'updated[]',
    errors: ['clip_not_found', 'not_visual'],
    example: {'fromClipId': 'c_1'},
  ),
  CommandSpec(
    name: 'clip.set_volume',
    label: 'Đổi âm lượng',
    feature: 'F-014',
    description: 'Volume of clips with sound. 1 = 100%, 4 = 400%.',
    params: object(
      {'clipIds': _clipIds, 'volume': number('Linear gain.', min: 0, max: 4)},
      required: ['clipIds', 'volume'],
    ),
    returns: 'changed',
    errors: ['clip_not_found', 'no_audio', 'volume_out_of_range'],
    example: {
      'clipIds': ['c_1'],
      'volume': 0.4,
    },
  ),
  CommandSpec(
    name: 'clip.set_muted',
    label: 'Tắt/bật tiếng clip',
    feature: 'F-014',
    description: 'Mute or unmute clips.',
    params: object(
      {'clipIds': _clipIds, 'muted': boolean('true = silent.')},
      required: ['clipIds', 'muted'],
    ),
    returns: 'changed',
    errors: ['clip_not_found', 'no_audio'],
    example: {
      'clipIds': ['c_1'],
      'muted': true,
    },
  ),
  CommandSpec(
    name: 'clip.set_speed',
    label: 'Đổi tốc độ',
    feature: 'F-009',
    description:
        'Constant speed of video and audio clips as a fraction num/den, 0.1x '
        'to 100x: {num: 3, den: 2} = 1.5x. The source range stays; the length '
        'on the timeline changes and later main-track clips move along. '
        'Pictures and text are skipped. A speed that would leave less than '
        '0.1 s is lowered; limited counts those clips.',
    params: object(
      {
        'clipIds': _clipIds,
        'num': integer('Numerator.', min: 1),
        'den': integer('Denominator.', min: 1),
        'keepPitch': boolean(
          'Voices keep their pitch. Default: as the clip has it (new clips: '
          'true).',
        ),
      },
      required: ['clipIds', 'num', 'den'],
    ),
    returns: 'count, skipped, limited?',
    errors: ['clip_not_found', 'no_speed', 'speed_out_of_range'],
    example: {
      'clipIds': ['c_1'],
      'num': 2,
      'den': 1,
    },
  ),
  CommandSpec(
    name: 'clip.fit_duration',
    label: 'Vừa với thời lượng',
    feature: 'F-009',
    description:
        'Set the speed so that the clip lasts durationSec on the timeline '
        '(speed rounded to 0.001x).',
    params: object(
      {
        'clipId': _clipId,
        'durationSec': number('Wanted length on the timeline.', min: 0),
      },
      required: ['clipId', 'durationSec'],
    ),
    returns: 'num, den, durationSec, limited?',
    errors: ['clip_not_found', 'no_speed', 'speed_out_of_range'],
    example: {'clipId': 'c_1', 'durationSec': 1},
  ),
  CommandSpec(
    name: 'clip.set_fade',
    label: 'Đặt fade âm thanh',
    feature: 'F-021',
    description:
        'Fade the sound of clips in at their start and out at their end, in '
        'timeline seconds; 0 = none. A side left out stays. Clips without '
        'sound are skipped. Fades longer than the room in the clip are cut '
        'down; limited counts those clips.',
    params: object(
      {
        'clipIds': _clipIds,
        'inSec': number('Fade in.', min: 0, max: 10),
        'outSec': number('Fade out.', min: 0, max: 10),
      },
      required: ['clipIds'],
    ),
    returns: 'count, skipped, limited?',
    errors: ['clip_not_found', 'no_audio'],
    example: {
      'clipIds': ['c_1'],
      'inSec': 0.6,
      'outSec': 0.5,
    },
  ),
  CommandSpec(
    name: 'clip.set_role',
    label: 'Đặt vai trò âm thanh',
    feature: 'F-018',
    description:
        'What audio clips are for. The speech recognition and the bad word '
        'scan leave music out unless the clip is named. Other kinds of clips '
        'are skipped.',
    params: object(
      {
        'clipIds': _clipIds,
        'role': str('Role.', oneOf: ['music', 'voice', 'other']),
      },
      required: ['clipIds', 'role'],
    ),
    returns: 'count, skipped',
    errors: ['clip_not_found', 'bad_role', 'not_audio'],
    example: {
      'clipIds': ['c_4'],
      'role': 'music',
    },
  ),
  CommandSpec(
    name: 'music.add',
    label: 'Thêm nhạc nền',
    feature: 'F-018',
    description:
        'Background music: the songs one after another from atSec on one free '
        'audio track, cut at the end of the video, at full volume with fades. '
        'Songs that would start after the end are skipped. Import the files '
        'first (media_import). Lower it under speech with music.auto_volume.',
    params: object(
      {
        'mediaIds': listOf(_mediaId, 'Songs in playing order.', min: 1),
        'atSec': number('Start of the first song.', min: 0),
      },
      required: ['mediaIds', 'atSec'],
    ),
    returns: 'clipIds, trackId, skipped, trimmed',
    errors: ['media_not_found', 'no_audio', 'track_limit', 'music_banned'],
    example: {
      'mediaIds': ['m_3'],
      'atSec': 0,
    },
  ),
  CommandSpec(
    name: 'music.fit_end',
    label: 'Khớp nhạc cuối video',
    feature: 'F-018',
    description:
        'Trim or extend a music clip to the end of the video, with a fade out '
        'of 3.5 s. Without clipId: the music clip that ends last. missingSec '
        '> 0 = the song is not long enough.',
    params: object({'clipId': _clipId}),
    returns: 'clipId, durationSec, missingSec',
    errors: [
      'clip_not_found',
      'not_audio',
      'no_music',
      'no_main_clip',
      'clip_too_short',
    ],
    example: {},
  ),
  CommandSpec(
    name: 'music.set_loop',
    label: 'Lặp bài nhạc',
    feature: 'F-018',
    description:
        'Repeat the song of a music clip, up to the end of the video (in a '
        'music region: of the region), or stop repeating, which cuts the clip '
        'to one pass. The song has to be 1 s or longer.',
    params: object(
      {'clipId': _clipId, 'loop': boolean('Repeat or not.')},
      required: ['clipId', 'loop'],
    ),
    returns: 'clipId, durationSec, loop',
    errors: [
      'clip_not_found',
      'not_audio',
      'loop_needs_music',
      'too_short_to_loop',
    ],
    example: {'clipId': 'c_4', 'loop': true},
  ),
  CommandSpec(
    name: 'music.replace',
    label: 'Thay bài nhạc',
    feature: 'F-018',
    description:
        'Put another song in the place of a music clip: same start, volume '
        'and fade in, from the beginning of the song, at most as long as the '
        'old clip.',
    params: object(
      {'clipId': _clipId, 'mediaId': _mediaId},
      required: ['clipId', 'mediaId'],
    ),
    returns: 'clipId, durationSec',
    errors: [
      'clip_not_found',
      'not_audio',
      'media_not_found',
      'no_audio',
      'music_banned',
    ],
    example: {'clipId': 'c_4', 'mediaId': 'm_3'},
  ),
  CommandSpec(
    name: 'music.auto_volume',
    label: 'Âm lượng nhạc tự động',
    feature: 'F-071',
    description:
        'Set the volume of music by what is on the main track: the app looks '
        'for speech, then puts volume points on the music (1 s ramps). voice '
        '= low under speech only; scenes = also by kind of scene (see '
        'scene.set_kind). Answers when done; the first time that can take a '
        'minute for a long video. Levels come from the settings of the app '
        'and multiply the clip volume, so use resetVolume when that is not 1. '
        'Not in a batch. Run it again after changing the video.',
    params: object(
      {
        'clipIds': listOf(
          str('Clip id.'),
          'Music clips. Default: all but the music of mute regions.',
          min: 1,
        ),
        'mode': str('What sets the level.', oneOf: ['voice', 'scenes']),
        'resetVolume': boolean('Also set the clip volume to 1.'),
        'userPoints': str(
          'What to do with points made by hand; needed when there are any.',
          oneOf: ['keep', 'overwrite'],
        ),
      },
      required: ['mode'],
    ),
    returns:
        'count, points, keptUserPoints, clamped (speech level raised to 0.1), '
        'skipped, noSpeech?, unheard? (clips that are missing or cannot be '
        'read, taken as silent)',
    errors: [
      'clip_not_found',
      'not_music',
      'no_music',
      'no_main_clip',
      'user_points_exist',
      'scenes_outdated',
      'model_missing',
      'auto_volume_running',
      'cancelled',
    ],
    example: {'mode': 'voice'},
  ),
  CommandSpec(
    name: 'clip.volume_kf.add',
    label: 'Thêm điểm âm lượng',
    feature: 'F-071',
    description:
        'Add a point to the volume line of a clip. Within one frame of '
        'another point, that one is changed instead.',
    params: object(
      {
        'clipId': _clipId,
        'timelineSec': number('Timeline time, inside the clip.', min: 0),
        'gain': number(
          'Factor on top of the clip volume. Default: the line there.',
          min: 0,
          max: 2,
        ),
        'curve': str(
          'Way to the next point. Default smooth.',
          oneOf: ['smooth', 'linear'],
        ),
      },
      required: ['clipId', 'timelineSec'],
    ),
    returns: 'pointId',
    errors: ['clip_not_found', 'no_audio', 'bad_gain'],
    example: {'clipId': 'c_4', 'timelineSec': 1, 'gain': 0.5},
  ),
  CommandSpec(
    name: 'clip.volume_kf.update',
    label: 'Sửa điểm âm lượng',
    feature: 'F-071',
    description:
        'Move a volume point or change its level. It stays between its '
        'neighbours and inside the clip.',
    params: object(
      {
        'clipId': _clipId,
        'pointId': _pointId,
        'timelineSec': number('New timeline time.', min: 0),
        'gain': number('Factor on top of the clip volume.', min: 0, max: 2),
        'curve': str('Way to the next point.', oneOf: ['smooth', 'linear']),
      },
      required: ['clipId', 'pointId'],
    ),
    returns: 'pointId',
    errors: ['clip_not_found', 'point_not_found', 'bad_gain'],
    example: {'clipId': 'c_4', 'pointId': 'p_1', 'gain': 0.3},
  ),
  CommandSpec(
    name: 'clip.volume_kf.delete',
    label: 'Xoá điểm âm lượng',
    feature: 'F-071',
    description: 'Delete volume points of a clip.',
    params: object(
      {
        'clipId': _clipId,
        'pointIds': listOf(_pointId, 'Points to delete.', min: 1),
      },
      required: ['clipId', 'pointIds'],
    ),
    returns: 'count',
    errors: ['clip_not_found', 'point_not_found'],
    example: {
      'clipId': 'c_4',
      'pointIds': ['p_1'],
    },
  ),
  CommandSpec(
    name: 'clip.volume_kf.clear',
    label: 'Xoá toàn bộ điểm âm lượng',
    feature: 'F-071',
    description:
        'Remove the volume line of clips: back to their constant volume.',
    params: object({'clipIds': _clipIds}, required: ['clipIds']),
    returns: 'count',
    errors: ['clip_not_found'],
    example: {
      'clipIds': ['c_4'],
    },
  ),
  CommandSpec(
    name: 'clip.volume_kf.set_enabled',
    label: 'Bật tắt điểm âm lượng',
    feature: 'F-071',
    description: 'Switch the volume line of clips off or on, points kept.',
    params: object(
      {'clipIds': _clipIds, 'enabled': boolean('Used or not.')},
      required: ['clipIds', 'enabled'],
    ),
    returns: 'count',
    errors: ['clip_not_found', 'no_keyframes'],
    example: {
      'clipIds': ['c_4'],
      'enabled': false,
    },
  ),
  CommandSpec(
    name: 'scene.set_kind',
    label: 'Đặt loại cảnh',
    feature: 'F-071',
    description:
        'Say what a part of the main track is, for music.auto_volume with '
        'mode scenes. Moves with the video. Does not change the music until '
        'that is run again.',
    params: object(
      {..._regionTimes, 'kind': str('Kind of scene.', oneOf: _sceneKinds)},
      required: ['startSec', 'endSec', 'kind'],
    ),
    returns: 'count',
    errors: ['bad_kind', 'bad_range', 'no_main_clip'],
    example: {'startSec': 0, 'endSec': 1, 'kind': 'teaser'},
  ),
  CommandSpec(
    name: 'scene.clear_kind',
    label: 'Bỏ loại cảnh đặt tay',
    feature: 'F-071',
    description: 'Back to the kind the app finds by itself.',
    params: object(_regionTimes, required: ['startSec', 'endSec']),
    returns: 'count',
    errors: ['bad_range', 'no_main_clip'],
    example: {'startSec': 0, 'endSec': 1},
  ),
  CommandSpec(
    name: 'background.set',
    label: 'Đổi nền canvas',
    feature: 'F-004',
    description:
        'What shows behind the pictures: a colour, the main-track clip '
        'blurred, or a picture of the media pool covering the canvas. '
        'Without clipIds it is the background of the project; with clipIds '
        'the own one of those main-track clips, which wins over it. null = '
        'back to the default (project: black, clip: that of the project).',
    params: object(
      {
        'clipIds': _clipIds,
        'background': object(
          {
            'type': str('Kind.', oneOf: ['color', 'blur', 'image']),
            'color': str('With color: "#RRGGBB".'),
            'blur': number(
              'With blur: strength in pixels of a 1080p canvas; 40 is usual.',
              min: 0,
              max: 100,
            ),
            'mediaId': str('With image: a picture of the media pool.'),
          },
          required: ['type'],
          nullable: true,
          description: 'null = default.',
        ),
      },
      required: ['background'],
    ),
    returns: 'changed',
    errors: [
      'clip_not_found',
      'bad_background',
      'not_main_track',
      'media_not_found',
    ],
    example: {
      'background': {'type': 'blur', 'blur': 40},
    },
  ),
  CommandSpec(
    name: 'clip.detach_audio',
    label: 'Tách tiếng',
    feature: 'F-014',
    description: 'Move the sound of a video clip to its own audio clip.',
    params: object({'clipId': _clipId}, required: ['clipId']),
    returns: 'clipId of the audio clip, trackId',
    errors: ['clip_not_found', 'no_audio', 'already_detached', 'track_limit'],
    example: {'clipId': 'c_1'},
  ),
  CommandSpec(
    name: 'track.set_muted',
    label: 'Tắt/bật tiếng track',
    feature: 'F-014',
    description: 'Mute or unmute a whole track.',
    params: object(
      {'trackId': str('Track id.'), 'muted': boolean('true = silent.')},
      required: ['trackId', 'muted'],
    ),
    returns: 'changed',
    errors: ['track_not_found'],
    example: {'trackId': 't_main', 'muted': true},
  ),
  CommandSpec(
    name: 'track.set_hidden',
    label: 'Ẩn/hiện track',
    feature: 'F-005',
    description: 'Hide or show the picture of a whole track.',
    params: object(
      {'trackId': str('Track id.'), 'hidden': boolean('true = not drawn.')},
      required: ['trackId', 'hidden'],
    ),
    returns: 'changed',
    errors: ['track_not_found'],
    example: {'trackId': 't_main', 'hidden': true},
  ),
  CommandSpec(
    name: 'text.add',
    label: 'Thêm chữ',
    feature: 'F-015',
    description:
        'Add a title or caption. "\\n" starts a new line. A title too long '
        'for its two lines is flagged in textLayout.flags (title_too_long), '
        'never shrunk: shorten it with text.update.',
    params: object({
      'content': str('Text, up to 1000 characters.'),
      'words': _words,
      'preset': _preset,
      'font': _font,
      'atSec': number('Start. Default 0.', min: 0),
      'durationSec': number('Default 3, or the end of the last word.', min: 0),
      'trackId': _trackId,
    }),
    returns: 'clipId, trackId, startSec, textLayout',
    errors: [
      'empty_text',
      'text_too_long',
      'unknown_preset',
      'bad_words',
      'bad_text',
      'track_limit',
    ],
    example: {'content': 'Câu hỏi\ncủa anh em', 'atSec': 0, 'durationSec': 4},
  ),
  CommandSpec(
    name: 'text.update',
    label: 'Sửa chữ',
    feature: 'F-015',
    description:
        'Change the text, words, preset or font of a text clip. Fields left '
        'out stay; font:null goes back to the font of the preset.',
    params: object(
      {
        'clipId': _clipId,
        'content': str('New text.'),
        'words': _words,
        'preset': _preset,
        'font': _font,
      },
      required: ['clipId'],
    ),
    returns: 'clipId, textLayout',
    errors: ['clip_not_found', 'not_text', 'empty_text', 'text_too_long'],
    example: {'clipId': 'c_text', 'content': 'Tiêu đề mới'},
  ),
  CommandSpec(
    name: 'captions.add',
    label: 'Thêm phụ đề',
    feature: 'F-036',
    description:
        'Add one caption on the caption track. Word times are estimated. '
        'For captions from speech use the tool captions_generate.',
    params: object(
      {
        'text': str('Words of the caption.'),
        'startSec': number('Start on the timeline.', min: 0),
        'endSec': number('Default: 1 s later, or the next caption.', min: 0),
      },
      required: ['text', 'startSec'],
    ),
    returns: 'clipId',
    errors: ['caption_overlap', 'empty_text', 'clip_too_short'],
    example: {'text': 'Xin chào cả nhà', 'startSec': 0, 'endSec': 1.5},
  ),
  CommandSpec(
    name: 'captions.update',
    label: 'Sửa phụ đề',
    feature: 'F-036',
    description:
        'Text or times of one caption. With the same number of words every '
        'word keeps its time; else the times are estimated.',
    params: object(
      {
        'clipId': _clipId,
        'text': str('New words.'),
        'startSec': number('New start on the timeline.', min: 0),
        'endSec': number('New end on the timeline.', min: 0),
      },
      required: ['clipId'],
    ),
    returns: 'clipId',
    errors: [
      'clip_not_found',
      'not_caption',
      'caption_overlap',
      'empty_text',
      'clip_too_short',
    ],
    example: {'clipId': 'c_1', 'text': 'Xin chào anh em'},
  ),
  CommandSpec(
    name: 'captions.split',
    label: 'Tách phụ đề',
    feature: 'F-036',
    description: 'Split a caption in two before the word wordIndex.',
    params: object(
      {
        'clipId': _clipId,
        'wordIndex': integer('First word of the second part, from 0.', min: 1),
      },
      required: ['clipId', 'wordIndex'],
    ),
    returns: 'leftId, rightId',
    errors: ['clip_not_found', 'not_caption', 'bad_split', 'clip_too_short'],
    example: {'clipId': 'c_1', 'wordIndex': 2},
  ),
  CommandSpec(
    name: 'captions.merge',
    label: 'Gộp phụ đề',
    feature: 'F-036',
    description: 'Join captions that follow one another into one.',
    params: object({'clipIds': _clipIds}, required: ['clipIds']),
    returns: 'clipId',
    errors: ['clip_not_found', 'not_caption', 'not_adjacent'],
    example: {
      'clipIds': ['c_1', 'c_2'],
    },
  ),
  CommandSpec(
    name: 'captions.replace',
    label: 'Tìm và thay trong phụ đề',
    feature: 'F-036',
    description: 'Find and replace whole words in all captions.',
    params: object(
      {
        'find': str('Word or phrase to look for.'),
        'replace': str('New text.'),
        'matchCase': boolean('Default false.'),
        'ignoreAccents': boolean('Default false.'),
      },
      required: ['find', 'replace'],
    ),
    returns: 'replaced, captions',
    errors: ['empty_text'],
    example: {'find': 'chào', 'replace': 'hello'},
  ),
  CommandSpec(
    name: 'captions.set_look',
    label: 'Đổi font mọi phụ đề',
    feature: 'F-036',
    description: 'One font for all captions.',
    params: object(
      {
        'look': object({'font': _font}, required: ['font']),
      },
      required: ['look'],
    ),
    returns: 'captions',
    errors: ['bad_text'],
    example: {
      'look': {
        'font': {'family': 'Be Vietnam Pro', 'weight': 700},
      },
    },
  ),
  CommandSpec(
    name: 'captions.import_srt',
    label: 'Nhập SRT',
    feature: 'F-036',
    description: 'Captions from the content of an SRT file.',
    params: object(
      {
        'srt': str('Content of the file.'),
        'replace': boolean('Default true: replaces all captions.'),
      },
      required: ['srt'],
    ),
    returns: 'count, errorLines',
    errors: ['bad_srt'],
    example: {'srt': '1\n00:00:00,000 --> 00:00:01,000\nXin chào\n'},
  ),
  CommandSpec(
    name: 'captions.clear',
    label: 'Xoá toàn bộ phụ đề',
    feature: 'F-036',
    description: 'Remove every caption.',
    params: object({}),
    returns: 'removed',
    errors: [],
    example: {},
  ),
  CommandSpec(
    name: 'layout.set',
    label: 'Bố cục nhiều vùng',
    feature: 'F-064',
    description:
        'Show parts of the source picture as layers on the canvas, e.g. the '
        'face camera above the game. Replaces the layout of the clips; an '
        'empty list shows the whole picture again. Takes the place of '
        'position, scale and crop. Bottom layer first.',
    params: object(
      {
        'clipIds': _clipIds,
        'regions': listOf(
          object(
            {
              'id': str('Keep it when changing an existing region.'),
              'name': str('For the list, e.g. "Facecam".'),
              'src': _rect('Part of the source picture, at least 0.05 a side.'),
              'box': _rect(
                'Place on the canvas, in fractions of the canvas; may reach '
                'outside it.',
                free: true,
              ),
              'fit': str(
                'When the shapes differ: fill = cover the box with the middle '
                'of the part, fit = show all of it. free (default) = the box '
                'has the shape of the part; crops like fill if it does not.',
                oneOf: ['free', 'fill', 'fit'],
              ),
              'radius': number(
                'Round corners, canvas pixels.',
                min: 0,
                max: 200,
              ),
              'border': number('Border, canvas pixels.', min: 0, max: 20),
              'borderColor': str('"#RRGGBB". Default white.'),
              'flipH': boolean('Mirror.'),
              'hidden': boolean('Not drawn.'),
            },
            required: ['src', 'box'],
          ),
          'At most 5.',
          max: 5,
        ),
      },
      required: ['clipIds', 'regions'],
    ),
    returns: 'count, skipped',
    errors: [
      'clip_not_found',
      'not_visual',
      'too_many_regions',
      'region_too_small',
      'region_out_of_range',
    ],
    example: {
      'clipIds': ['c_1'],
      'regions': [
        {
          'name': 'Game',
          'src': {'x': 0.25, 'y': 0, 'w': 0.75, 'h': 1},
          'box': {'x': 0, 'y': 0.3333, 'w': 1, 'h': 0.6667},
          'fit': 'fill',
        },
        {
          'name': 'Facecam',
          'src': {'x': 0, 'y': 0, 'w': 0.25, 'h': 0.4},
          'box': {'x': 0, 'y': 0, 'w': 1, 'h': 0.3333},
          'fit': 'fill',
        },
      ],
    },
  ),
  CommandSpec(
    name: 'regions.add',
    label: 'Che từ tục',
    feature: 'F-051',
    description:
        'Mute short parts of clips: the sound there (all of it, music too) '
        'is replaced by "piu", silenced or lowered, and captions show "piu". '
        'Regions follow their clip; touching ones become one. Style fields '
        'next to "regions" apply to all of them. To find swear words use the '
        'tool profanity_scan. With purpose music it silences copyrighted '
        'music instead; put other music there with regions.set_music.',
    params: object(
      {
        'regions': listOf(
          object(
            {
              'clipId': _clipId,
              ..._regionTimes,
              ..._muteStyle,
              ..._musicRegion,
            },
            required: ['clipId', 'startSec', 'endSec'],
          ),
          'At least 20 ms each, inside the clip.',
          min: 1,
        ),
        ..._muteStyle,
        ..._musicRegion,
      },
      required: ['regions'],
    ),
    returns:
        'count, regions, widened (made 0.5 s long), merged (older music '
        'regions taken in)',
    errors: ['clip_not_found', 'no_audio', 'region_too_short', 'bad_mode'],
    example: {
      'regions': [
        {'clipId': 'c_1', 'startSec': 0.2, 'endSec': 0.6, 'count': 2},
      ],
      'mode': 'sound',
    },
  ),
  CommandSpec(
    name: 'regions.update',
    label: 'Sửa vùng che tiếng',
    feature: 'F-051',
    description:
        'Change how muted regions sound, or (with clipId and regionId) the '
        'times of one region. "all" means every muted word; regions of '
        'music are named one by one and cannot have mode sound.',
    params: object({
      'all': boolean('Every muted word of the project.'),
      'regions': _regionRefs,
      'clipId': _clipId,
      'regionId': str('One region.'),
      ..._regionTimes,
      ..._muteStyle,
      ..._musicRegion,
    }),
    returns: 'count, widened, merged, muted (mode sound became mute)',
    errors: [
      'region_not_found',
      'region_too_short',
      'clip_not_found',
      'bad_mode',
    ],
    example: {'all': true, 'mode': 'mute'},
  ),
  CommandSpec(
    name: 'regions.set_music',
    label: 'Thay nhạc vùng',
    feature: 'F-055',
    description:
        'Put a song in the place of a music region: from its beginning, as '
        'long as the region, with the fades of the region, as a clip on an '
        'audio track. A region that has one gets the new song in the same '
        'clip. Import the file first (media_import).',
    params: object(
      {
        'clipId': _clipId,
        'regionId': _regionId,
        'mediaId': _mediaId,
        'loop': boolean('Repeat a song shorter than the region.'),
      },
      required: ['clipId', 'regionId', 'mediaId'],
    ),
    returns: 'musicClipId, trackId, startSec, durationSec',
    errors: [
      'region_not_found',
      'not_music_region',
      'media_not_found',
      'no_audio',
      'track_limit',
      'too_short_to_loop',
      'music_banned',
    ],
    example: {'clipId': 'c_1', 'regionId': 'r_1', 'mediaId': 'm_3'},
  ),
  CommandSpec(
    name: 'regions.realign_music',
    label: 'Căn nhạc theo vùng',
    feature: 'F-055',
    description:
        'Put the replacement of a music region back on the region after one '
        'of them was moved or changed.',
    params: object(
      {'clipId': _clipId, 'regionId': _regionId},
      required: ['clipId', 'regionId'],
    ),
    returns: 'musicClipId, trackId, startSec, durationSec',
    errors: [
      'region_not_found',
      'not_music_region',
      'no_region_music',
      'track_limit',
    ],
    example: {'clipId': 'c_1', 'regionId': 'r_1'},
  ),
  CommandSpec(
    name: 'regions.clear_music',
    label: 'Gỡ nhạc thay thế',
    feature: 'F-055',
    description:
        'Delete the replacement of a music region; the region stays muted.',
    params: object(
      {'clipId': _clipId, 'regionId': _regionId},
      required: ['clipId', 'regionId'],
    ),
    returns: 'removed',
    errors: ['region_not_found', 'not_music_region', 'no_region_music'],
    example: {'clipId': 'c_1', 'regionId': 'r_1'},
  ),
  CommandSpec(
    name: 'regions.remove',
    label: 'Bỏ che tiếng',
    feature: 'F-051',
    description: 'Give muted parts their sound back.',
    params: object({
      'all': boolean(
        'Every muted word of the project, or with purpose music every music '
        'region.',
      ),
      'purpose': _musicRegion['purpose']!,
      'regions': _regionRefs,
      'clipId': _clipId,
      'regionId': str('One region.'),
    }),
    returns: 'count',
    errors: ['region_not_found', 'clip_not_found'],
    example: {'clipId': 'c_1', 'regionId': 'r_1'},
  ),
  CommandSpec(
    name: 'subclip.add',
    label: 'Tạo clip con',
    feature: 'F-074',
    description:
        'Mark a range of the timeline as a child clip (highlight), exported '
        'as a file of its own. At least 1 s, no overlap. It gets a code '
        '(HL01...) by timeline order; read it from project_get_state.',
    params: object(
      {
        'startSec': number('Start on the timeline.', min: 0),
        'endSec': number('End on the timeline.', min: 0),
        'title': _subclipTitle,
      },
      required: ['startSec', 'endSec'],
    ),
    returns: 'subclipId',
    errors: ['subclip_overlap', 'subclip_too_short', 'subclip_limit'],
    example: {'startSec': 0, 'endSec': 2},
  ),
  CommandSpec(
    name: 'subclip.update',
    label: 'Sửa clip con',
    feature: 'F-074',
    description: 'Move the edges of a child clip or change its title.',
    params: object(
      {
        'subclipId': _subclipId,
        'startSec': number('New start.', min: 0),
        'endSec': number('New end.', min: 0),
        'title': _subclipTitle,
      },
      required: ['subclipId'],
    ),
    returns: 'changed',
    errors: ['subclip_not_found', 'subclip_overlap', 'subclip_too_short'],
    example: {'subclipId': 's_1', 'title': 'Câu hỏi đầu tiên'},
  ),
  CommandSpec(
    name: 'subclip.remove',
    label: 'Xoá clip con',
    feature: 'F-074',
    description: 'Remove the marks only; the timeline stays as it is.',
    params: object(
      {
        'subclipIds': listOf(
          str('Child clip id.'),
          'Child clip ids, without repeats.',
          min: 1,
        ),
      },
      required: ['subclipIds'],
    ),
    returns: 'changed',
    errors: ['subclip_not_found'],
    example: {
      'subclipIds': ['s_1'],
    },
  ),
  CommandSpec(
    name: 'subclip.split_part',
    label: 'Chia phần',
    feature: 'F-063',
    description:
        'Divide a long talkshow in parts at a time: the first call makes two, '
        'the next ones cut the part that is there. Parts are child clips '
        'marked "part", numbered 01, 02... by place, always covering the '
        'whole timeline without a gap: subclip.update moves a border, '
        'subclip.remove merges with the part before. Not in a project with '
        'ordinary child clips.',
    params: object(
      {
        'atSec': number('Border on the timeline.', min: 0),
        'liveDate': str('MMDDYYYY for the file names, if none is set yet.'),
      },
      required: ['atSec'],
    ),
    returns: 'leftId, subclipId (the part on the right)',
    errors: ['part_too_short', 'has_subclips', 'subclip_limit'],
    example: {'atSec': 1},
  ),
  CommandSpec(
    name: 'subclip.autocut',
    label: 'Autocut highlight',
    feature: 'F-074',
    description:
        'Highlight format for a child clip, or for a range (which becomes '
        'one): 16:9 picture centred on black in a 9:16 project, plus the '
        'title. Never exports. Without content the title stays, or the '
        'result is flagged no_title.',
    params: object({
      'subclipId': _subclipId,
      'startSec': number('Range start, instead of subclipId.', min: 0),
      'endSec': number('Range end.', min: 0),
      'content': str('Title, up to 2 lines ("\\n" between them).'),
      'keepText': boolean(
        'true = a title already there is kept. Default false: content '
        'replaces it.',
      ),
    }),
    returns: 'subclipId, createdSubclip, titleClipId, textLayout, flags',
    errors: [
      'not_portrait',
      'subclip_not_found',
      'subclip_overlap',
      'subclip_too_short',
    ],
    example: {'subclipId': 's_1', 'content': 'Câu hỏi\ncủa anh em'},
  ),
  CommandSpec(
    name: 'subclip.set_title_font',
    label: 'Đổi font mọi tiêu đề clip con',
    feature: 'F-074',
    description: 'Font of the titles of all child clips, also future ones.',
    params: object({'font': _font}, required: ['font']),
    returns: 'updated',
    errors: ['bad_text'],
    example: {
      'font': {'family': 'Be Vietnam Pro', 'weight': 700},
    },
  ),
  CommandSpec(
    name: 'subclip.set_options',
    label: 'Đổi cách đặt tên clip con',
    feature: 'F-074',
    description:
        'File names of child clips made by the app: first HL number, name '
        'template and live date. null = default.',
    params: object({
      'startNumber': integer('First number.', min: 1, max: 999),
      'nameTemplate': str(
        'Variables {ngày live}, {HL}, {title}, {tên dự án}. Default '
        '{ngày live}_{HL}_{title}.',
        nullable: true,
      ),
      'liveDate': str('MMDDYYYY.', nullable: true),
    }),
    returns: 'changed',
    errors: [],
    example: {'startNumber': 5},
  ),
  CommandSpec(
    name: 'media.relink',
    label: 'Liên kết lại media',
    feature: 'F-001',
    description:
        'Point a media entry at another file (moved or replaced). The file is '
        'only read. A duration differing by more than 0.1 s is refused '
        'unless force is true; clips may then be cut.',
    params: object(
      {
        'mediaId': _mediaId,
        'path': str('Absolute path of a local file.'),
        'force': boolean('Accept another duration.'),
      },
      required: ['mediaId', 'path'],
    ),
    returns: 'truncatedClips[]',
    errors: ['media_not_found', 'duration_mismatch', 'NOT_FOUND'],
    example: {'mediaId': 'm_1', 'path': r'D:\Videos\clip.mp4'},
    permissionNote: 'confirm with force:true',
  ),
  CommandSpec(
    name: 'project.set_name',
    label: 'Đổi tên dự án',
    feature: 'F-001',
    description: 'Rename the open project.',
    params: object({'name': str('1-100 characters.')}, required: ['name']),
    returns: 'changed',
    errors: ['invalid_name'],
    example: {'name': 'Talkshow 23-12'},
  ),
  CommandSpec(
    name: 'project.set_creator',
    label: 'Đổi creator',
    feature: 'F-051',
    description: 'Creator the project is for; null = none.',
    params: object(
      {'creatorId': str('e.g. "PewPew".', nullable: true)},
      required: ['creatorId'],
    ),
    returns: 'changed',
    errors: ['invalid_creator'],
    example: {'creatorId': 'PewPew'},
  ),
  CommandSpec(
    name: 'project.set_aspect',
    label: 'Đổi tỉ lệ khung',
    feature: 'F-003',
    description: 'Canvas aspect ratio of the project.',
    params: object(
      {
        'aspect': str('Ratio.', oneOf: ['9:16', '16:9', '1:1', '4:5']),
      },
      required: ['aspect'],
    ),
    returns: 'changed',
    errors: ['unsupported_aspect'],
    example: {'aspect': '16:9'},
    permission: Permission.confirm,
  ),
  CommandSpec(
    name: 'text.set_motion',
    label: 'Đặt chữ động',
    feature: 'F-016',
    description:
        'How text clips come in and go out. Captions and other clips are '
        'skipped. In and out together never last longer than the clip: what '
        'is set now gets less then, see limited. The highlight title stands '
        'still by default.',
    params: object(
      {
        'clipIds': _clipIds,
        'in': _motion('Way in.'),
        'out': _motion('Way out.'),
      },
      required: ['clipIds'],
    ),
    returns: 'count, skipped, limited [{clipId, side, durationSec}]',
    errors: ['clip_not_found', 'not_text', 'clip_too_short', 'bad_value'],
    example: {
      'clipIds': ['c_text'],
      'in': {'kind': 'slide', 'dir': 'up', 'durationSec': 0.4},
      'out': null,
    },
  ),
  CommandSpec(
    name: 'text.apply_motion_to_track',
    label: 'Áp chữ động cho cả track',
    feature: 'F-016',
    description:
        'Gives all text clips of the same track the motion of this one, in '
        'and out, also when it has none.',
    params: object({'fromClipId': _clipId}, required: ['fromClipId']),
    returns: 'count, limited',
    errors: ['clip_not_found', 'not_text', 'clip_too_short'],
    example: {'fromClipId': 'c_text'},
  ),
  CommandSpec(
    name: 'clip.set_opacity',
    label: 'Đặt độ đục',
    feature: 'F-031',
    description:
        'Opacity of video and image clips on any track, 0 = hidden (its sound '
        'still plays), 1 = solid. The canvas background is not part of it.',
    params: object(
      {
        'clipIds': _clipIds,
        'opacity': number('In steps of 0.01.', min: 0, max: 1),
      },
      required: ['clipIds', 'opacity'],
    ),
    returns: 'count, skipped',
    errors: ['clip_not_found', 'not_visual', 'bad_value'],
    example: {
      'clipIds': ['c_1'],
      'opacity': 0.5,
    },
  ),
  CommandSpec(
    name: 'clip.set_frame',
    label: 'Đặt bo góc và viền',
    feature: 'F-031',
    description:
        'Rounded corners and border of overlay clips, in pixels of the 1080p '
        'canvas. A field left out stays. Clips of the main track and clips '
        'with a layout are skipped.',
    params: object(
      {
        'clipIds': _clipIds,
        'radius': number('Corner radius.', min: 0, max: 200),
        'border': number('Border width.', min: 0, max: 20),
        'borderColor': str('"#RRGGBB".'),
      },
      required: ['clipIds'],
    ),
    returns: 'count, skipped',
    errors: ['clip_not_found', 'not_overlay', 'bad_value'],
    example: {
      'clipIds': ['c_layer'],
      'radius': 24,
      'border': 4,
      'borderColor': '#FFFFFF',
    },
  ),
  CommandSpec(
    name: 'overlay.add',
    label: 'Thêm lớp chồng',
    feature: 'F-031',
    description:
        'Lay a picture (3 s) or a whole video over the video: 35% of the '
        'frame, top right corner, on the top layer, or on a new one when that '
        'is taken. Import the file first (media_import). For several parts of '
        'one clip use layout.set.',
    params: object(
      {
        'mediaId': _mediaId,
        'atSec': number('Start.', min: 0),
        'trackId': str(
          'Overlay track to use if it is free there. Default: the top one.',
        ),
        'durationSec': number('Length. Default: see above.', min: 0.1),
      },
      required: ['mediaId', 'atSec'],
    ),
    returns: 'clipId, trackId, startSec',
    errors: ['media_not_found', 'media_no_video', 'track_limit'],
    example: {'mediaId': 'm_1', 'atSec': 0},
  ),
  CommandSpec(
    name: 'overlay.place',
    label: 'Đặt vị trí lớp',
    feature: 'F-031',
    description:
        'Put overlay clips at a corner, an edge or the centre of the frame, '
        '40 px from the edges. The size stays.',
    params: object(
      {
        'clipIds': _clipIds,
        'anchor': str(
          't top, b bottom, l left, r right, c centre.',
          oneOf: ['tl', 't', 'tr', 'l', 'c', 'r', 'bl', 'b', 'br'],
        ),
      },
      required: ['clipIds', 'anchor'],
    ),
    returns: 'count, skipped',
    errors: ['clip_not_found', 'not_overlay', 'bad_value'],
    example: {
      'clipIds': ['c_layer'],
      'anchor': 'bl',
    },
  ),
  CommandSpec(
    name: 'overlay.reorder',
    label: 'Đổi thứ tự lớp',
    feature: 'F-031',
    description:
        'Move an overlay clip past the other ones on screen at the same time. '
        'Its time stays. Text is always above all layers. layer 1 = lowest.',
    params: object(
      {
        'clipId': _clipId,
        'to': str(
          'up, down = past one layer.',
          oneOf: ['up', 'down', 'top', 'bottom'],
        ),
      },
      required: ['clipId', 'to'],
    ),
    returns: 'clipId, trackId, layer, layers',
    errors: ['clip_not_found', 'not_overlay', 'track_limit', 'bad_value'],
    example: {'clipId': 'c_layer', 'to': 'top'},
  ),
  CommandSpec(
    name: 'overlay.cover',
    label: 'Phủ ảnh suốt video',
    feature: 'F-031',
    description:
        'Stretch an overlay picture, e.g. a logo, from the start to the end '
        'of the main track. It does not follow later changes of the length.',
    params: object({'clipId': _clipId}, required: ['clipId']),
    returns: 'clipId, trackId, durationSec',
    errors: [
      'clip_not_found',
      'not_overlay',
      'not_image',
      'no_main_clip',
      'track_limit',
    ],
    example: {'clipId': 'c_layer'},
  ),
  CommandSpec(
    name: 'project.set_fps',
    label: 'Đổi tốc độ khung hình',
    feature: 'F-001',
    description: 'Frame rate of the project.',
    params: object(
      {
        'fps': object(
          {
            'num': integer('Numerator, e.g. 30 or 30000.', min: 1),
            'den': integer('Denominator, e.g. 1 or 1001.', min: 1),
          },
          required: ['num', 'den'],
        ),
      },
      required: ['fps'],
    ),
    returns: 'changed',
    errors: ['unsupported_fps'],
    example: {
      'fps': {'num': 60, 'den': 1},
    },
    permission: Permission.confirm,
  ),
];

final Map<String, CommandSpec> controlCommandsByName = {
  for (final c in controlCommands) c.name: c,
};

/// The closest names to [name], best first.
List<String> closestNames(String name, Iterable<String> known) {
  int distance(String a, String b) {
    var prev = List.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = [i];
      for (var j = 1; j <= b.length; j++) {
        cur.add(
          math.min(
            math.min(cur[j - 1], prev[j]) + 1,
            prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
          ),
        );
      }
      prev = cur;
    }
    return prev.last;
  }

  final scored = [
    for (final k in known)
      (k.contains(name) || name.contains(k) ? 0 : distance(name, k), k),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [
    for (final (d, k) in scored.take(3))
      if (d <= math.max(3, name.length ~/ 2)) k,
  ];
}

/// Looks up `command['cmd']`; throws `unknown_command` / `bad_params`.
CommandSpec checkCommandName(Object? command) {
  if (command is! Map || command['cmd'] is! String) {
    throw const ControlException(
      ControlError.badParams,
      'a command is an object with a string "cmd"',
      details: {'param': 'cmd'},
    );
  }
  final name = command['cmd'] as String;
  final spec = controlCommandsByName[name];
  if (spec == null) {
    if (name.startsWith('voice.') || name.startsWith('record')) {
      throw const ControlException(
        ControlError.notAllowed,
        'only the user can use the microphone, in the app',
      );
    }
    if (name == 'media.add') {
      throw const ControlException(
        ControlError.unknownCommand,
        'use the media_import tool to add files',
        details: {
          'suggestions': ['media_import'],
        },
      );
    }
    final near = closestNames(name, controlCommandsByName.keys);
    throw ControlException(
      ControlError.unknownCommand,
      'unknown command "$name"',
      details: {'suggestions': near},
    );
  }
  return spec;
}

/// Checks the name and every parameter.
CommandSpec checkCommand(Object? command) {
  final spec = checkCommandName(command);
  checkSchema(_secondsView(command, spec.params), spec.params);
  return spec;
}

/// The command as the schema describes it: no `cmd`, `…Fl` seen as `…Sec`
/// (both are accepted).
Object? _secondsView(Object? v, Json schema) {
  if (v is Map) {
    final props = schema['properties'] as Map? ?? const {};
    return <String, Object?>{
      for (final e in v.entries)
        if (e.key == 'cmd' && !props.containsKey('cmd'))
          ...{}
        else if (e.key case final String k
            when k.endsWith('Fl') &&
                e.value is int &&
                props.containsKey('${k.substring(0, k.length - 2)}Sec'))
          '${k.substring(0, k.length - 2)}Sec':
              (e.value as int) / flicksPerSecond
        else
          '${e.key}': _secondsView(
            e.value,
            (props[e.key] as Map?)?.cast() ?? const {},
          ),
    };
  }
  if (v is List) {
    final items = (schema['items'] as Map?)?.cast<String, Object?>();
    return [for (final e in v) _secondsView(e, items ?? const {})];
  }
  return v;
}
