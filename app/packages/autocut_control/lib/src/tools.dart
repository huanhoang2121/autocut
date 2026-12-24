// The tools of the channel: the same set for MCP and for the CLI.

import 'commands.dart';
import 'protocol.dart';
import 'schema.dart';

class ToolSpec {
  const ToolSpec(this.name, this.permission, this.description, this.input);

  final String name;
  final Permission permission;
  final String description;
  final Json input;

  Json toMcp() => {
    'name': name,
    'description': description,
    'inputSchema': input,
    'annotations': {
      'readOnlyHint': permission == Permission.read,
      'destructiveHint': permission == Permission.confirm,
      'openWorldHint': false,
    },
  };
}

final Json _command = object(
  {'cmd': str('Command name, e.g. "clip.split".')},
  required: ['cmd'],
  open: true,
  description:
      '{"cmd":"clip.split","atSec":3}. See commands_list for all commands.',
);
final _label = str('Short name of the undo step, shown to the user.');
final _expect = integer(
  'Fail with revision_conflict when the project is no longer at this '
  'revision, i.e. someone edited it since you read it.',
);

final List<ToolSpec> controlTools = [
  ToolSpec(
    'app_status',
    Permission.read,
    'State of the running Autocut: open project (name, aspect, fps, '
        'duration, revision), playhead, selection, playing or not, whether '
        'the user is in the middle of an edit, running exports. Start here.',
    object({}),
  ),
  ToolSpec(
    'project_get_state',
    Permission.read,
    'The whole open project: settings, media files, tracks, clips, texts, '
        'child clips (highlights) and undo history. Times are in seconds.',
    object({
      'detail': str(
        'compact (default) = what matters for editing; full = every stored '
        'field, plus exact engine times (...Fl).',
        oneOf: ['compact', 'full'],
      ),
    }),
  ),
  ToolSpec(
    'timeline_query',
    Permission.read,
    'Part of the timeline: clips filtered by id, track, type or time. '
        'Cheaper than project_get_state for large projects.',
    object({
      'ids': listOf(str('Clip id.'), 'Only these clips.'),
      'fromSec': number('Only clips ending after this.', min: 0),
      'toSec': number('Only clips starting before this.', min: 0),
      'trackId': str('Only this track.'),
      'types': listOf(
        str('Clip type.', oneOf: ['video', 'audio', 'image', 'text']),
        'Only these types.',
      ),
      'detail': str('As in project_get_state.', oneOf: ['compact', 'full']),
      'limit': integer('Default 100.', min: 1, max: 500),
      'cursor': integer('nextCursor of the previous page.', min: 0),
    }),
  ),
  ToolSpec(
    'commands_list',
    Permission.read,
    'All edit commands with a one-line description and permission.',
    object({}),
  ),
  ToolSpec(
    'commands_describe',
    Permission.read,
    'Parameters, results, errors and an example of edit commands. Read this '
        'before using a command for the first time.',
    object({'names': listOf(str('Command name.'), 'Default: all.')}),
  ),
  ToolSpec(
    'command_execute',
    Permission.edit,
    'Run one edit command on the open project. The user sees the change at '
        'once; it is one undo step. Returns the new revision and the ids '
        'created, changed and removed.',
    object(
      {'command': _command, 'label': _label, 'expectRevision': _expect},
      required: ['command'],
    ),
  ),
  ToolSpec(
    'command_batch',
    Permission.edit,
    'Run up to 1000 edit commands as ONE undo step, all or nothing: when one '
        'fails nothing is applied and failedIndex tells which. A later command '
        'can use a result of an earlier one: {"\$ref":"#0.clipId"} is the '
        'clipId returned by the first command.',
    object(
      {
        'commands': listOf(_command, 'In order.', min: 1, max: 1000),
        'label': _label,
        'expectRevision': _expect,
      },
      required: ['commands'],
    ),
  ),
  ToolSpec(
    'history_undo',
    Permission.edit,
    'Undo the last step, only if you made it (otherwise undo_not_owned).',
    object({}),
  ),
  ToolSpec(
    'history_redo',
    Permission.edit,
    'Redo the step you undid last.',
    object({}),
  ),
  ToolSpec(
    'playhead_seek',
    Permission.edit,
    'Move the playhead the user sees.',
    object(
      {'atSec': number('Timeline position.', min: 0)},
      required: ['atSec'],
    ),
  ),
  ToolSpec(
    'playback_play',
    Permission.edit,
    'Play from the playhead.',
    object({}),
  ),
  ToolSpec('playback_pause', Permission.edit, 'Pause.', object({})),
  ToolSpec(
    'preview_snapshot',
    Permission.read,
    'Pictures of the finished video at given times, with all edits. Does not '
        'move the playhead. Use it to check your work.',
    object({
      'atSec': listOf(
        number('Timeline position.', min: 0),
        'Default: the playhead.',
        min: 1,
        max: 20,
      ),
      'maxSide': integer(
        'Longer side in pixels. Default 960.',
        min: 64,
        max: 1920,
      ),
    }),
  ),
  ToolSpec(
    'media_import',
    Permission.edit,
    'Add local media files to the project (they are only read). One undo '
        'step. Files already in the project are reused.',
    object(
      {
        'paths': listOf(
          str('Absolute path of a local file.'),
          'Files, in order.',
          min: 1,
          max: 200,
        ),
        'toTimeline': boolean(
          'Also append them to the timeline. Default false.',
        ),
      },
      required: ['paths'],
    ),
  ),
  ToolSpec(
    'project_list',
    Permission.read,
    'Projects on this machine, newest first.',
    object({}),
  ),
  ToolSpec(
    'project_create',
    Permission.edit,
    'Create a project. It is not opened: use project_open.',
    object(
      {
        'name': str('1-100 characters.'),
        'aspect': str('Default 9:16.', oneOf: ['9:16', '16:9', '1:1', '4:5']),
        'creatorId': str('Creator, e.g. "PewPew".'),
      },
      required: ['name'],
    ),
  ),
  ToolSpec(
    'project_open',
    Permission.confirm,
    'Open another project in the app window. The user is asked first.',
    object(
      {'projectId': str('From project_list or project_create.')},
      required: ['projectId'],
    ),
  ),
  ToolSpec(
    'project_close',
    Permission.confirm,
    'Save and close the open project. The user is asked first.',
    object({}),
  ),
  ToolSpec(
    'captions_generate',
    Permission.edit,
    'Recognise Vietnamese speech on this computer and put short karaoke '
        'captions on the caption track, in the background. Replaces the '
        'captions there, except those written or changed by hand. Follow it '
        'with captions_status. One undo step.',
    object({
      'clipIds': listOf(
        str('Clip id.'),
        'Only the sound of these clips. Default: startSec-endSec.',
        min: 1,
      ),
      'startSec': number('Timeline range. Default: everything.', min: 0),
      'endSec': number('End of the range.', min: 0),
      'maxWords': integer('Words per caption. Default 3.', min: 1, max: 5),
      'keepEdited': boolean('Default true.'),
    }),
  ),
  ToolSpec(
    'captions_status',
    Permission.read,
    'State of the last captions_generate, and all captions as SRT text on '
        'request.',
    object({'srt': boolean('Also return the captions as SRT.')}),
  ),
  ToolSpec(
    'captions_cancel',
    Permission.edit,
    'Stop the recognition. Finished parts are kept for the next run.',
    object({}),
  ),
  ToolSpec(
    'profanity_scan',
    Permission.edit,
    'Listen on this computer for Vietnamese swear words of the word list, in '
        'the background. By itself it changes nothing: read what was found '
        'with profanity_status, then mute with the command regions.add. With '
        'apply it mutes the sure ones at the end (one undo step).',
    object({
      'clipIds': listOf(
        str('Clip id.'),
        'Only the sound of these clips. Default: startSec-endSec.',
        min: 1,
      ),
      'startSec': number('Timeline range. Default: everything.', min: 0),
      'endSec': number('End of the range.', min: 0),
      'apply': boolean('Default false. Doubtful words are left out.'),
      ...muteStyleFields,
    }),
  ),
  ToolSpec(
    'profanity_status',
    Permission.read,
    'State of the last profanity_scan. When done: "matches" with times, the '
        'words around them, "reason" (risky = often a normal word, literal = '
        'maybe meant literally) and "selected" (sure); "heavy" = ranges with '
        'so much swearing that some may be missed.',
    object({}),
  ),
  ToolSpec('profanity_cancel', Permission.edit, 'Stop the scan.', object({})),
  ToolSpec(
    'export_start',
    Permission.edit,
    'Export the open project to an MP4 file, in the background. Never '
        'overwrites: an existing file gives file_exists. Follow it with '
        'export_status.',
    object(
      {
        'path': str(
          'Absolute path of the new .mp4 file; the folder must exist.',
        ),
        'subclipId': str(
          'Only this child clip (F-074). A good export marks it as exported.',
        ),
        'shortSide': integer('Resolution: 720, 1080 (default), 1440 or 2160.'),
        'fps': integer('24, 25, 30, 50 or 60. Default: as the project.'),
        'quality': str(
          'Default recommended.',
          oneOf: ['low', 'recommended', 'high'],
        ),
        'encoder': str(
          'fast = hardware (default), quality = x264.',
          oneOf: ['fast', 'quality'],
        ),
      },
      required: ['path'],
    ),
  ),
  ToolSpec(
    'export_status',
    Permission.read,
    'Progress and result of exports started over this channel.',
    object({'exportId': integer('Default: all.')}),
  ),
  ToolSpec(
    'export_cancel',
    Permission.edit,
    'Stop an export.',
    object({'exportId': integer('From export_start.')}, required: ['exportId']),
  ),
];

final Map<String, ToolSpec> controlToolsByName = {
  for (final t in controlTools) t.name: t,
};
