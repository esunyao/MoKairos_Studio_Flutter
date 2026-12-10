part of 'models.dart';

/// 归档清单中的画布尺寸与原点约定。
final class CanvasSpec extends _Model {
  const CanvasSpec({
    required this.width,
    required this.height,
    required this.origin,
  });
  final int width;
  final int height;
  final String origin;
  factory CanvasSpec.fromJson(Map<String, dynamic> json) => CanvasSpec(
    width: json['width'] as int,
    height: json['height'] as int,
    origin: json['origin'] as String,
  );
  @override
  Map<String, dynamic> toJson() => {
    'width': width,
    'height': height,
    'origin': origin,
  };
  CanvasSpec copyWith({int? width, int? height, String? origin}) => CanvasSpec(
    width: width ?? this.width,
    height: height ?? this.height,
    origin: origin ?? this.origin,
  );
}

/// 清单中的画面、图元与文本计数。
final class ManifestStats extends _Model {
  const ManifestStats({
    required this.frameCount,
    required this.graphicCount,
    required this.textCount,
  });
  final int frameCount;
  final int graphicCount;
  final int textCount;
  factory ManifestStats.fromJson(Map<String, dynamic> json) => ManifestStats(
    frameCount: json['frameCount'] as int,
    graphicCount: json['graphicCount'] as int,
    textCount: json['textCount'] as int,
  );
  @override
  Map<String, dynamic> toJson() => {
    'frameCount': frameCount,
    'graphicCount': graphicCount,
    'textCount': textCount,
  };
  ManifestStats copyWith({
    int? frameCount,
    int? graphicCount,
    int? textCount,
  }) => ManifestStats(
    frameCount: frameCount ?? this.frameCount,
    graphicCount: graphicCount ?? this.graphicCount,
    textCount: textCount ?? this.textCount,
  );
}

/// 归档清单、当前版本与文档统计。
final class MkuiManifest extends _Model {
  const MkuiManifest({
    required this.format,
    this.schemaVersion = 1,
    required this.appVersion,
    required this.projectId,
    required this.name,
    this.description = '',
    required this.robotRole,
    required this.canvas,
    required this.activeFrameId,
    this.headCommitId,
    required this.commitCount,
    required this.stats,
    required this.createdAt,
    required this.updatedAt,
  });
  final String format;
  final int schemaVersion;
  final String appVersion;
  final String projectId;
  final String name;
  final String description;
  final RobotRole2027 robotRole;
  final CanvasSpec canvas;
  final String activeFrameId;
  final String? headCommitId;
  final int commitCount;
  final ManifestStats stats;
  final String createdAt;
  final String updatedAt;
  factory MkuiManifest.fromJson(Map<String, dynamic> json) => MkuiManifest(
    format: json['format'] as String,
    schemaVersion: json['schemaVersion'] as int,
    appVersion: json['appVersion'] as String,
    projectId: json['projectId'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
    robotRole: RobotRole2027.fromJson(json['robotRole'] as String),
    canvas: CanvasSpec.fromJson(json['canvas'] as Map<String, dynamic>),
    activeFrameId: json['activeFrameId'] as String,
    headCommitId: json['headCommitId'] as String?,
    commitCount: json['commitCount'] as int,
    stats: ManifestStats.fromJson(json['stats'] as Map<String, dynamic>),
    createdAt: json['createdAt'] as String,
    updatedAt: json['updatedAt'] as String,
  );
  @override
  Map<String, dynamic> toJson() => {
    'format': format,
    'schemaVersion': schemaVersion,
    'appVersion': appVersion,
    'projectId': projectId,
    'name': name,
    'description': description,
    'robotRole': robotRole.jsonValue,
    'canvas': canvas.toJson(),
    'activeFrameId': activeFrameId,
    'headCommitId': headCommitId,
    'commitCount': commitCount,
    'stats': stats.toJson(),
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };
  MkuiManifest copyWith({
    String? format,
    int? schemaVersion,
    String? appVersion,
    String? projectId,
    String? name,
    String? description,
    RobotRole2027? robotRole,
    CanvasSpec? canvas,
    String? activeFrameId,
    Object? headCommitId = _absent,
    int? commitCount,
    ManifestStats? stats,
    String? createdAt,
    String? updatedAt,
  }) => MkuiManifest(
    format: format ?? this.format,
    schemaVersion: schemaVersion ?? this.schemaVersion,
    appVersion: appVersion ?? this.appVersion,
    projectId: projectId ?? this.projectId,
    name: name ?? this.name,
    description: description ?? this.description,
    robotRole: robotRole ?? this.robotRole,
    canvas: canvas ?? this.canvas,
    activeFrameId: activeFrameId ?? this.activeFrameId,
    headCommitId: identical(headCommitId, _absent)
        ? this.headCommitId
        : headCommitId as String?,
    commitCount: commitCount ?? this.commitCount,
    stats: stats ?? this.stats,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// 一次版本快照的元数据与校验摘要。
final class VersionCommitEntry extends _Model {
  const VersionCommitEntry({
    required this.commitId,
    this.parentId,
    this.versionTag,
    required this.message,
    required this.author,
    required this.createdAt,
    required this.sha256,
    required this.frameCount,
    required this.graphicCount,
    required this.textCount,
  });
  final String commitId;
  final String? parentId;
  final String? versionTag;
  final String message;
  final String author;
  final String createdAt;
  final String sha256;
  final int frameCount;
  final int graphicCount;
  final int textCount;
  factory VersionCommitEntry.fromJson(Map<String, dynamic> json) =>
      VersionCommitEntry(
        commitId: json['commitId'] as String,
        parentId: json['parentId'] as String?,
        versionTag: json['versionTag'] as String?,
        message: json['message'] as String,
        author: json['author'] as String,
        createdAt: json['createdAt'] as String,
        sha256: json['sha256'] as String,
        frameCount: json['frameCount'] as int,
        graphicCount: json['graphicCount'] as int,
        textCount: json['textCount'] as int,
      );
  @override
  Map<String, dynamic> toJson() => {
    'commitId': commitId,
    'parentId': parentId,
    'versionTag': versionTag,
    'message': message,
    'author': author,
    'createdAt': createdAt,
    'sha256': sha256,
    'frameCount': frameCount,
    'graphicCount': graphicCount,
    'textCount': textCount,
  };
  VersionCommitEntry copyWith({
    String? commitId,
    Object? parentId = _absent,
    Object? versionTag = _absent,
    String? message,
    String? author,
    String? createdAt,
    String? sha256,
    int? frameCount,
    int? graphicCount,
    int? textCount,
  }) => VersionCommitEntry(
    commitId: commitId ?? this.commitId,
    parentId: identical(parentId, _absent)
        ? this.parentId
        : parentId as String?,
    versionTag: identical(versionTag, _absent)
        ? this.versionTag
        : versionTag as String?,
    message: message ?? this.message,
    author: author ?? this.author,
    createdAt: createdAt ?? this.createdAt,
    sha256: sha256 ?? this.sha256,
    frameCount: frameCount ?? this.frameCount,
    graphicCount: graphicCount ?? this.graphicCount,
    textCount: textCount ?? this.textCount,
  );
}

/// 归档中的当前版本与有序提交历史。
final class VersionIndex extends _Model {
  VersionIndex({this.headCommitId, List<VersionCommitEntry> commits = const []})
    : commits = List.unmodifiable(commits);
  final String? headCommitId;
  final List<VersionCommitEntry> commits;
  factory VersionIndex.fromJson(Map<String, dynamic> json) => VersionIndex(
    headCommitId: json['headCommitId'] as String?,
    commits: (json['commits'] as List)
        .map(
          (item) => VersionCommitEntry.fromJson(item as Map<String, dynamic>),
        )
        .toList(),
  );
  @override
  Map<String, dynamic> toJson() => {
    'headCommitId': headCommitId,
    'commits': commits.map((item) => item.toJson()).toList(),
  };
  VersionIndex copyWith({
    Object? headCommitId = _absent,
    List<VersionCommitEntry>? commits,
  }) => VersionIndex(
    headCommitId: identical(headCommitId, _absent)
        ? this.headCommitId
        : headCommitId as String?,
    commits: commits ?? this.commits,
  );
}

/// 归档附带的配置文本、用户代码和库模板覆写。
final class CodegenBundle extends _Model {
  CodegenBundle({
    required this.profileToml,
    Map<String, String> codeFiles = const {},
    Map<String, String> libOverrides = const {},
  }) : codeFiles = Map.unmodifiable(codeFiles),
       libOverrides = Map.unmodifiable(libOverrides);
  final String profileToml;
  final Map<String, String> codeFiles;
  final Map<String, String> libOverrides;
  factory CodegenBundle.fromJson(Map<String, dynamic> json) => CodegenBundle(
    profileToml: json['profileToml'] as String,
    codeFiles: json.containsKey('codeFiles')
        ? Map<String, String>.from(json['codeFiles'] as Map)
        : const {},
    libOverrides: json.containsKey('libOverrides')
        ? Map<String, String>.from(json['libOverrides'] as Map)
        : const {},
  );
  @override
  Map<String, dynamic> toJson() => {
    'profileToml': profileToml,
    'codeFiles': codeFiles,
    'libOverrides': libOverrides,
  };
  CodegenBundle copyWith({
    String? profileToml,
    Map<String, String>? codeFiles,
    Map<String, String>? libOverrides,
  }) => CodegenBundle(
    profileToml: profileToml ?? this.profileToml,
    codeFiles: codeFiles ?? this.codeFiles,
    libOverrides: libOverrides ?? this.libOverrides,
  );
}

/// 读取归档得到的文档、历史与可选的代码包。
final class OpenedMkuiProject extends _Model {
  const OpenedMkuiProject({
    required this.filePath,
    required this.manifest,
    required this.document,
    required this.history,
    required this.archiveSizeBytes,
    this.codegen,
  });
  final String filePath;
  final MkuiManifest manifest;
  final MkuiDocument document;
  final VersionIndex history;
  final int archiveSizeBytes;
  final CodegenBundle? codegen;
  factory OpenedMkuiProject.fromJson(
    Map<String, dynamic> json,
  ) => OpenedMkuiProject(
    filePath: json['filePath'] as String,
    manifest: MkuiManifest.fromJson(json['manifest'] as Map<String, dynamic>),
    document: MkuiDocument.fromJson(json['document'] as Map<String, dynamic>),
    history: VersionIndex.fromJson(json['history'] as Map<String, dynamic>),
    archiveSizeBytes: json['archiveSizeBytes'] as int,
    codegen: json['codegen'] == null
        ? null
        : CodegenBundle.fromJson(json['codegen'] as Map<String, dynamic>),
  );
  @override
  Map<String, dynamic> toJson() => {
    'filePath': filePath,
    'manifest': manifest.toJson(),
    'document': document.toJson(),
    'history': history.toJson(),
    'archiveSizeBytes': archiveSizeBytes,
    if (codegen != null) 'codegen': codegen!.toJson(),
  };
  OpenedMkuiProject copyWith({
    String? filePath,
    MkuiManifest? manifest,
    MkuiDocument? document,
    VersionIndex? history,
    int? archiveSizeBytes,
    Object? codegen = _absent,
  }) => OpenedMkuiProject(
    filePath: filePath ?? this.filePath,
    manifest: manifest ?? this.manifest,
    document: document ?? this.document,
    history: history ?? this.history,
    archiveSizeBytes: archiveSizeBytes ?? this.archiveSizeBytes,
    codegen: identical(codegen, _absent)
        ? this.codegen
        : codegen as CodegenBundle?,
  );
}

/// 保存归档后返回的清单与大小统计。
final class SavedMkuiReceipt extends _Model {
  const SavedMkuiReceipt({
    required this.filePath,
    required this.manifest,
    required this.archiveSizeBytes,
    required this.msgpackBytes,
  });
  final String filePath;
  final MkuiManifest manifest;
  final int archiveSizeBytes;
  final int msgpackBytes;
  factory SavedMkuiReceipt.fromJson(Map<String, dynamic> json) =>
      SavedMkuiReceipt(
        filePath: json['filePath'] as String,
        manifest: MkuiManifest.fromJson(
          json['manifest'] as Map<String, dynamic>,
        ),
        archiveSizeBytes: json['archiveSizeBytes'] as int,
        msgpackBytes: json['msgpackBytes'] as int,
      );
  @override
  Map<String, dynamic> toJson() => {
    'filePath': filePath,
    'manifest': manifest.toJson(),
    'archiveSizeBytes': archiveSizeBytes,
    'msgpackBytes': msgpackBytes,
  };
  SavedMkuiReceipt copyWith({
    String? filePath,
    MkuiManifest? manifest,
    int? archiveSizeBytes,
    int? msgpackBytes,
  }) => SavedMkuiReceipt(
    filePath: filePath ?? this.filePath,
    manifest: manifest ?? this.manifest,
    archiveSizeBytes: archiveSizeBytes ?? this.archiveSizeBytes,
    msgpackBytes: msgpackBytes ?? this.msgpackBytes,
  );
}

/// 最近工程列表中的文件位置与版本概要。
final class RecentProjectEntry extends _Model {
  const RecentProjectEntry({
    required this.projectId,
    required this.name,
    required this.filePath,
    required this.robotRole,
    required this.frameCount,
    required this.graphicCount,
    this.headCommitId,
    required this.commitCount,
    required this.updatedAt,
  });
  final String projectId;
  final String name;
  final String filePath;
  final RobotRole2027 robotRole;
  final int frameCount;
  final int graphicCount;
  final String? headCommitId;
  final int commitCount;
  final String updatedAt;
  factory RecentProjectEntry.fromJson(Map<String, dynamic> json) =>
      RecentProjectEntry(
        projectId: json['projectId'] as String,
        name: json['name'] as String,
        filePath: json['filePath'] as String,
        robotRole: RobotRole2027.fromJson(json['robotRole'] as String),
        frameCount: json['frameCount'] as int,
        graphicCount: json['graphicCount'] as int,
        headCommitId: json['headCommitId'] as String?,
        commitCount: json['commitCount'] as int,
        updatedAt: json['updatedAt'] as String,
      );
  @override
  Map<String, dynamic> toJson() => {
    'projectId': projectId,
    'name': name,
    'filePath': filePath,
    'robotRole': robotRole.jsonValue,
    'frameCount': frameCount,
    'graphicCount': graphicCount,
    'headCommitId': headCommitId,
    'commitCount': commitCount,
    'updatedAt': updatedAt,
  };
  RecentProjectEntry copyWith({
    String? projectId,
    String? name,
    String? filePath,
    RobotRole2027? robotRole,
    int? frameCount,
    int? graphicCount,
    Object? headCommitId = _absent,
    int? commitCount,
    String? updatedAt,
  }) => RecentProjectEntry(
    projectId: projectId ?? this.projectId,
    name: name ?? this.name,
    filePath: filePath ?? this.filePath,
    robotRole: robotRole ?? this.robotRole,
    frameCount: frameCount ?? this.frameCount,
    graphicCount: graphicCount ?? this.graphicCount,
    headCommitId: identical(headCommitId, _absent)
        ? this.headCommitId
        : headCommitId as String?,
    commitCount: commitCount ?? this.commitCount,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
