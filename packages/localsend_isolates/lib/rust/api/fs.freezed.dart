// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'fs.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$FsOpRequest {

 String get root;
/// Create a copy of FsOpRequest
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsOpRequestCopyWith<FsOpRequest> get copyWith => _$FsOpRequestCopyWithImpl<FsOpRequest>(this as FsOpRequest, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsOpRequest&&(identical(other.root, root) || other.root == root));
}


@override
int get hashCode => Object.hash(runtimeType,root);

@override
String toString() {
  return 'FsOpRequest(root: $root)';
}


}

/// @nodoc
abstract mixin class $FsOpRequestCopyWith<$Res>  {
  factory $FsOpRequestCopyWith(FsOpRequest value, $Res Function(FsOpRequest) _then) = _$FsOpRequestCopyWithImpl;
@useResult
$Res call({
 String root
});




}
/// @nodoc
class _$FsOpRequestCopyWithImpl<$Res>
    implements $FsOpRequestCopyWith<$Res> {
  _$FsOpRequestCopyWithImpl(this._self, this._then);

  final FsOpRequest _self;
  final $Res Function(FsOpRequest) _then;

/// Create a copy of FsOpRequest
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? root = null,}) {
  return _then(_self.copyWith(
root: null == root ? _self.root : root // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [FsOpRequest].
extension FsOpRequestPatterns on FsOpRequest {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FsOpRequest_Mkdir value)?  mkdir,TResult Function( FsOpRequest_Remove value)?  remove,TResult Function( FsOpRequest_Move value)?  move,TResult Function( FsOpRequest_Copy value)?  copy,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FsOpRequest_Mkdir() when mkdir != null:
return mkdir(_that);case FsOpRequest_Remove() when remove != null:
return remove(_that);case FsOpRequest_Move() when move != null:
return move(_that);case FsOpRequest_Copy() when copy != null:
return copy(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FsOpRequest_Mkdir value)  mkdir,required TResult Function( FsOpRequest_Remove value)  remove,required TResult Function( FsOpRequest_Move value)  move,required TResult Function( FsOpRequest_Copy value)  copy,}){
final _that = this;
switch (_that) {
case FsOpRequest_Mkdir():
return mkdir(_that);case FsOpRequest_Remove():
return remove(_that);case FsOpRequest_Move():
return move(_that);case FsOpRequest_Copy():
return copy(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FsOpRequest_Mkdir value)?  mkdir,TResult? Function( FsOpRequest_Remove value)?  remove,TResult? Function( FsOpRequest_Move value)?  move,TResult? Function( FsOpRequest_Copy value)?  copy,}){
final _that = this;
switch (_that) {
case FsOpRequest_Mkdir() when mkdir != null:
return mkdir(_that);case FsOpRequest_Remove() when remove != null:
return remove(_that);case FsOpRequest_Move() when move != null:
return move(_that);case FsOpRequest_Copy() when copy != null:
return copy(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String root,  String path)?  mkdir,TResult Function( String root,  String path,  bool recursive)?  remove,TResult Function( String root,  String from,  String to,  bool overwrite)?  move,TResult Function( String root,  String from,  String to,  bool overwrite)?  copy,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FsOpRequest_Mkdir() when mkdir != null:
return mkdir(_that.root,_that.path);case FsOpRequest_Remove() when remove != null:
return remove(_that.root,_that.path,_that.recursive);case FsOpRequest_Move() when move != null:
return move(_that.root,_that.from,_that.to,_that.overwrite);case FsOpRequest_Copy() when copy != null:
return copy(_that.root,_that.from,_that.to,_that.overwrite);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String root,  String path)  mkdir,required TResult Function( String root,  String path,  bool recursive)  remove,required TResult Function( String root,  String from,  String to,  bool overwrite)  move,required TResult Function( String root,  String from,  String to,  bool overwrite)  copy,}) {final _that = this;
switch (_that) {
case FsOpRequest_Mkdir():
return mkdir(_that.root,_that.path);case FsOpRequest_Remove():
return remove(_that.root,_that.path,_that.recursive);case FsOpRequest_Move():
return move(_that.root,_that.from,_that.to,_that.overwrite);case FsOpRequest_Copy():
return copy(_that.root,_that.from,_that.to,_that.overwrite);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String root,  String path)?  mkdir,TResult? Function( String root,  String path,  bool recursive)?  remove,TResult? Function( String root,  String from,  String to,  bool overwrite)?  move,TResult? Function( String root,  String from,  String to,  bool overwrite)?  copy,}) {final _that = this;
switch (_that) {
case FsOpRequest_Mkdir() when mkdir != null:
return mkdir(_that.root,_that.path);case FsOpRequest_Remove() when remove != null:
return remove(_that.root,_that.path,_that.recursive);case FsOpRequest_Move() when move != null:
return move(_that.root,_that.from,_that.to,_that.overwrite);case FsOpRequest_Copy() when copy != null:
return copy(_that.root,_that.from,_that.to,_that.overwrite);case _:
  return null;

}
}

}

/// @nodoc


class FsOpRequest_Mkdir extends FsOpRequest {
  const FsOpRequest_Mkdir({required this.root, required this.path}): super._();
  

@override final  String root;
 final  String path;

/// Create a copy of FsOpRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsOpRequest_MkdirCopyWith<FsOpRequest_Mkdir> get copyWith => _$FsOpRequest_MkdirCopyWithImpl<FsOpRequest_Mkdir>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsOpRequest_Mkdir&&(identical(other.root, root) || other.root == root)&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode => Object.hash(runtimeType,root,path);

@override
String toString() {
  return 'FsOpRequest.mkdir(root: $root, path: $path)';
}


}

/// @nodoc
abstract mixin class $FsOpRequest_MkdirCopyWith<$Res> implements $FsOpRequestCopyWith<$Res> {
  factory $FsOpRequest_MkdirCopyWith(FsOpRequest_Mkdir value, $Res Function(FsOpRequest_Mkdir) _then) = _$FsOpRequest_MkdirCopyWithImpl;
@override @useResult
$Res call({
 String root, String path
});




}
/// @nodoc
class _$FsOpRequest_MkdirCopyWithImpl<$Res>
    implements $FsOpRequest_MkdirCopyWith<$Res> {
  _$FsOpRequest_MkdirCopyWithImpl(this._self, this._then);

  final FsOpRequest_Mkdir _self;
  final $Res Function(FsOpRequest_Mkdir) _then;

/// Create a copy of FsOpRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? root = null,Object? path = null,}) {
  return _then(FsOpRequest_Mkdir(
root: null == root ? _self.root : root // ignore: cast_nullable_to_non_nullable
as String,path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FsOpRequest_Remove extends FsOpRequest {
  const FsOpRequest_Remove({required this.root, required this.path, required this.recursive}): super._();
  

@override final  String root;
 final  String path;
 final  bool recursive;

/// Create a copy of FsOpRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsOpRequest_RemoveCopyWith<FsOpRequest_Remove> get copyWith => _$FsOpRequest_RemoveCopyWithImpl<FsOpRequest_Remove>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsOpRequest_Remove&&(identical(other.root, root) || other.root == root)&&(identical(other.path, path) || other.path == path)&&(identical(other.recursive, recursive) || other.recursive == recursive));
}


@override
int get hashCode => Object.hash(runtimeType,root,path,recursive);

@override
String toString() {
  return 'FsOpRequest.remove(root: $root, path: $path, recursive: $recursive)';
}


}

/// @nodoc
abstract mixin class $FsOpRequest_RemoveCopyWith<$Res> implements $FsOpRequestCopyWith<$Res> {
  factory $FsOpRequest_RemoveCopyWith(FsOpRequest_Remove value, $Res Function(FsOpRequest_Remove) _then) = _$FsOpRequest_RemoveCopyWithImpl;
@override @useResult
$Res call({
 String root, String path, bool recursive
});




}
/// @nodoc
class _$FsOpRequest_RemoveCopyWithImpl<$Res>
    implements $FsOpRequest_RemoveCopyWith<$Res> {
  _$FsOpRequest_RemoveCopyWithImpl(this._self, this._then);

  final FsOpRequest_Remove _self;
  final $Res Function(FsOpRequest_Remove) _then;

/// Create a copy of FsOpRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? root = null,Object? path = null,Object? recursive = null,}) {
  return _then(FsOpRequest_Remove(
root: null == root ? _self.root : root // ignore: cast_nullable_to_non_nullable
as String,path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,recursive: null == recursive ? _self.recursive : recursive // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FsOpRequest_Move extends FsOpRequest {
  const FsOpRequest_Move({required this.root, required this.from, required this.to, required this.overwrite}): super._();
  

@override final  String root;
 final  String from;
 final  String to;
 final  bool overwrite;

/// Create a copy of FsOpRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsOpRequest_MoveCopyWith<FsOpRequest_Move> get copyWith => _$FsOpRequest_MoveCopyWithImpl<FsOpRequest_Move>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsOpRequest_Move&&(identical(other.root, root) || other.root == root)&&(identical(other.from, from) || other.from == from)&&(identical(other.to, to) || other.to == to)&&(identical(other.overwrite, overwrite) || other.overwrite == overwrite));
}


@override
int get hashCode => Object.hash(runtimeType,root,from,to,overwrite);

@override
String toString() {
  return 'FsOpRequest.move(root: $root, from: $from, to: $to, overwrite: $overwrite)';
}


}

/// @nodoc
abstract mixin class $FsOpRequest_MoveCopyWith<$Res> implements $FsOpRequestCopyWith<$Res> {
  factory $FsOpRequest_MoveCopyWith(FsOpRequest_Move value, $Res Function(FsOpRequest_Move) _then) = _$FsOpRequest_MoveCopyWithImpl;
@override @useResult
$Res call({
 String root, String from, String to, bool overwrite
});




}
/// @nodoc
class _$FsOpRequest_MoveCopyWithImpl<$Res>
    implements $FsOpRequest_MoveCopyWith<$Res> {
  _$FsOpRequest_MoveCopyWithImpl(this._self, this._then);

  final FsOpRequest_Move _self;
  final $Res Function(FsOpRequest_Move) _then;

/// Create a copy of FsOpRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? root = null,Object? from = null,Object? to = null,Object? overwrite = null,}) {
  return _then(FsOpRequest_Move(
root: null == root ? _self.root : root // ignore: cast_nullable_to_non_nullable
as String,from: null == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String,to: null == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as String,overwrite: null == overwrite ? _self.overwrite : overwrite // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class FsOpRequest_Copy extends FsOpRequest {
  const FsOpRequest_Copy({required this.root, required this.from, required this.to, required this.overwrite}): super._();
  

@override final  String root;
 final  String from;
 final  String to;
 final  bool overwrite;

/// Create a copy of FsOpRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsOpRequest_CopyCopyWith<FsOpRequest_Copy> get copyWith => _$FsOpRequest_CopyCopyWithImpl<FsOpRequest_Copy>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsOpRequest_Copy&&(identical(other.root, root) || other.root == root)&&(identical(other.from, from) || other.from == from)&&(identical(other.to, to) || other.to == to)&&(identical(other.overwrite, overwrite) || other.overwrite == overwrite));
}


@override
int get hashCode => Object.hash(runtimeType,root,from,to,overwrite);

@override
String toString() {
  return 'FsOpRequest.copy(root: $root, from: $from, to: $to, overwrite: $overwrite)';
}


}

/// @nodoc
abstract mixin class $FsOpRequest_CopyCopyWith<$Res> implements $FsOpRequestCopyWith<$Res> {
  factory $FsOpRequest_CopyCopyWith(FsOpRequest_Copy value, $Res Function(FsOpRequest_Copy) _then) = _$FsOpRequest_CopyCopyWithImpl;
@override @useResult
$Res call({
 String root, String from, String to, bool overwrite
});




}
/// @nodoc
class _$FsOpRequest_CopyCopyWithImpl<$Res>
    implements $FsOpRequest_CopyCopyWith<$Res> {
  _$FsOpRequest_CopyCopyWithImpl(this._self, this._then);

  final FsOpRequest_Copy _self;
  final $Res Function(FsOpRequest_Copy) _then;

/// Create a copy of FsOpRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? root = null,Object? from = null,Object? to = null,Object? overwrite = null,}) {
  return _then(FsOpRequest_Copy(
root: null == root ? _self.root : root // ignore: cast_nullable_to_non_nullable
as String,from: null == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String,to: null == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as String,overwrite: null == overwrite ? _self.overwrite : overwrite // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$FsRequestPayload {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsRequestPayload);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'FsRequestPayload()';
}


}

/// @nodoc
class $FsRequestPayloadCopyWith<$Res>  {
$FsRequestPayloadCopyWith(FsRequestPayload _, $Res Function(FsRequestPayload) __);
}


/// Adds pattern-matching-related methods to [FsRequestPayload].
extension FsRequestPayloadPatterns on FsRequestPayload {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FsRequestPayload_Info value)?  info,TResult Function( FsRequestPayload_List value)?  list,TResult Function( FsRequestPayload_Stat value)?  stat,TResult Function( FsRequestPayload_Read value)?  read,TResult Function( FsRequestPayload_UploadPlan value)?  uploadPlan,TResult Function( FsRequestPayload_UploadWrite value)?  uploadWrite,TResult Function( FsRequestPayload_Op value)?  op,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FsRequestPayload_Info() when info != null:
return info(_that);case FsRequestPayload_List() when list != null:
return list(_that);case FsRequestPayload_Stat() when stat != null:
return stat(_that);case FsRequestPayload_Read() when read != null:
return read(_that);case FsRequestPayload_UploadPlan() when uploadPlan != null:
return uploadPlan(_that);case FsRequestPayload_UploadWrite() when uploadWrite != null:
return uploadWrite(_that);case FsRequestPayload_Op() when op != null:
return op(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FsRequestPayload_Info value)  info,required TResult Function( FsRequestPayload_List value)  list,required TResult Function( FsRequestPayload_Stat value)  stat,required TResult Function( FsRequestPayload_Read value)  read,required TResult Function( FsRequestPayload_UploadPlan value)  uploadPlan,required TResult Function( FsRequestPayload_UploadWrite value)  uploadWrite,required TResult Function( FsRequestPayload_Op value)  op,}){
final _that = this;
switch (_that) {
case FsRequestPayload_Info():
return info(_that);case FsRequestPayload_List():
return list(_that);case FsRequestPayload_Stat():
return stat(_that);case FsRequestPayload_Read():
return read(_that);case FsRequestPayload_UploadPlan():
return uploadPlan(_that);case FsRequestPayload_UploadWrite():
return uploadWrite(_that);case FsRequestPayload_Op():
return op(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FsRequestPayload_Info value)?  info,TResult? Function( FsRequestPayload_List value)?  list,TResult? Function( FsRequestPayload_Stat value)?  stat,TResult? Function( FsRequestPayload_Read value)?  read,TResult? Function( FsRequestPayload_UploadPlan value)?  uploadPlan,TResult? Function( FsRequestPayload_UploadWrite value)?  uploadWrite,TResult? Function( FsRequestPayload_Op value)?  op,}){
final _that = this;
switch (_that) {
case FsRequestPayload_Info() when info != null:
return info(_that);case FsRequestPayload_List() when list != null:
return list(_that);case FsRequestPayload_Stat() when stat != null:
return stat(_that);case FsRequestPayload_Read() when read != null:
return read(_that);case FsRequestPayload_UploadPlan() when uploadPlan != null:
return uploadPlan(_that);case FsRequestPayload_UploadWrite() when uploadWrite != null:
return uploadWrite(_that);case FsRequestPayload_Op() when op != null:
return op(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  info,TResult Function( FsListRequest request)?  list,TResult Function( FsStatRequest request)?  stat,TResult Function( FsDownloadRequest request)?  read,TResult Function( FsUploadRequest request)?  uploadPlan,TResult Function( FsUploadRequest request)?  uploadWrite,TResult Function( FsOpRequest request)?  op,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FsRequestPayload_Info() when info != null:
return info();case FsRequestPayload_List() when list != null:
return list(_that.request);case FsRequestPayload_Stat() when stat != null:
return stat(_that.request);case FsRequestPayload_Read() when read != null:
return read(_that.request);case FsRequestPayload_UploadPlan() when uploadPlan != null:
return uploadPlan(_that.request);case FsRequestPayload_UploadWrite() when uploadWrite != null:
return uploadWrite(_that.request);case FsRequestPayload_Op() when op != null:
return op(_that.request);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  info,required TResult Function( FsListRequest request)  list,required TResult Function( FsStatRequest request)  stat,required TResult Function( FsDownloadRequest request)  read,required TResult Function( FsUploadRequest request)  uploadPlan,required TResult Function( FsUploadRequest request)  uploadWrite,required TResult Function( FsOpRequest request)  op,}) {final _that = this;
switch (_that) {
case FsRequestPayload_Info():
return info();case FsRequestPayload_List():
return list(_that.request);case FsRequestPayload_Stat():
return stat(_that.request);case FsRequestPayload_Read():
return read(_that.request);case FsRequestPayload_UploadPlan():
return uploadPlan(_that.request);case FsRequestPayload_UploadWrite():
return uploadWrite(_that.request);case FsRequestPayload_Op():
return op(_that.request);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  info,TResult? Function( FsListRequest request)?  list,TResult? Function( FsStatRequest request)?  stat,TResult? Function( FsDownloadRequest request)?  read,TResult? Function( FsUploadRequest request)?  uploadPlan,TResult? Function( FsUploadRequest request)?  uploadWrite,TResult? Function( FsOpRequest request)?  op,}) {final _that = this;
switch (_that) {
case FsRequestPayload_Info() when info != null:
return info();case FsRequestPayload_List() when list != null:
return list(_that.request);case FsRequestPayload_Stat() when stat != null:
return stat(_that.request);case FsRequestPayload_Read() when read != null:
return read(_that.request);case FsRequestPayload_UploadPlan() when uploadPlan != null:
return uploadPlan(_that.request);case FsRequestPayload_UploadWrite() when uploadWrite != null:
return uploadWrite(_that.request);case FsRequestPayload_Op() when op != null:
return op(_that.request);case _:
  return null;

}
}

}

/// @nodoc


class FsRequestPayload_Info extends FsRequestPayload {
  const FsRequestPayload_Info(): super._();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsRequestPayload_Info);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'FsRequestPayload.info()';
}


}




/// @nodoc


class FsRequestPayload_List extends FsRequestPayload {
  const FsRequestPayload_List({required this.request}): super._();
  

 final  FsListRequest request;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsRequestPayload_ListCopyWith<FsRequestPayload_List> get copyWith => _$FsRequestPayload_ListCopyWithImpl<FsRequestPayload_List>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsRequestPayload_List&&(identical(other.request, request) || other.request == request));
}


@override
int get hashCode => Object.hash(runtimeType,request);

@override
String toString() {
  return 'FsRequestPayload.list(request: $request)';
}


}

/// @nodoc
abstract mixin class $FsRequestPayload_ListCopyWith<$Res> implements $FsRequestPayloadCopyWith<$Res> {
  factory $FsRequestPayload_ListCopyWith(FsRequestPayload_List value, $Res Function(FsRequestPayload_List) _then) = _$FsRequestPayload_ListCopyWithImpl;
@useResult
$Res call({
 FsListRequest request
});




}
/// @nodoc
class _$FsRequestPayload_ListCopyWithImpl<$Res>
    implements $FsRequestPayload_ListCopyWith<$Res> {
  _$FsRequestPayload_ListCopyWithImpl(this._self, this._then);

  final FsRequestPayload_List _self;
  final $Res Function(FsRequestPayload_List) _then;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? request = null,}) {
  return _then(FsRequestPayload_List(
request: null == request ? _self.request : request // ignore: cast_nullable_to_non_nullable
as FsListRequest,
  ));
}


}

/// @nodoc


class FsRequestPayload_Stat extends FsRequestPayload {
  const FsRequestPayload_Stat({required this.request}): super._();
  

 final  FsStatRequest request;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsRequestPayload_StatCopyWith<FsRequestPayload_Stat> get copyWith => _$FsRequestPayload_StatCopyWithImpl<FsRequestPayload_Stat>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsRequestPayload_Stat&&(identical(other.request, request) || other.request == request));
}


@override
int get hashCode => Object.hash(runtimeType,request);

@override
String toString() {
  return 'FsRequestPayload.stat(request: $request)';
}


}

/// @nodoc
abstract mixin class $FsRequestPayload_StatCopyWith<$Res> implements $FsRequestPayloadCopyWith<$Res> {
  factory $FsRequestPayload_StatCopyWith(FsRequestPayload_Stat value, $Res Function(FsRequestPayload_Stat) _then) = _$FsRequestPayload_StatCopyWithImpl;
@useResult
$Res call({
 FsStatRequest request
});




}
/// @nodoc
class _$FsRequestPayload_StatCopyWithImpl<$Res>
    implements $FsRequestPayload_StatCopyWith<$Res> {
  _$FsRequestPayload_StatCopyWithImpl(this._self, this._then);

  final FsRequestPayload_Stat _self;
  final $Res Function(FsRequestPayload_Stat) _then;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? request = null,}) {
  return _then(FsRequestPayload_Stat(
request: null == request ? _self.request : request // ignore: cast_nullable_to_non_nullable
as FsStatRequest,
  ));
}


}

/// @nodoc


class FsRequestPayload_Read extends FsRequestPayload {
  const FsRequestPayload_Read({required this.request}): super._();
  

 final  FsDownloadRequest request;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsRequestPayload_ReadCopyWith<FsRequestPayload_Read> get copyWith => _$FsRequestPayload_ReadCopyWithImpl<FsRequestPayload_Read>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsRequestPayload_Read&&(identical(other.request, request) || other.request == request));
}


@override
int get hashCode => Object.hash(runtimeType,request);

@override
String toString() {
  return 'FsRequestPayload.read(request: $request)';
}


}

/// @nodoc
abstract mixin class $FsRequestPayload_ReadCopyWith<$Res> implements $FsRequestPayloadCopyWith<$Res> {
  factory $FsRequestPayload_ReadCopyWith(FsRequestPayload_Read value, $Res Function(FsRequestPayload_Read) _then) = _$FsRequestPayload_ReadCopyWithImpl;
@useResult
$Res call({
 FsDownloadRequest request
});




}
/// @nodoc
class _$FsRequestPayload_ReadCopyWithImpl<$Res>
    implements $FsRequestPayload_ReadCopyWith<$Res> {
  _$FsRequestPayload_ReadCopyWithImpl(this._self, this._then);

  final FsRequestPayload_Read _self;
  final $Res Function(FsRequestPayload_Read) _then;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? request = null,}) {
  return _then(FsRequestPayload_Read(
request: null == request ? _self.request : request // ignore: cast_nullable_to_non_nullable
as FsDownloadRequest,
  ));
}


}

/// @nodoc


class FsRequestPayload_UploadPlan extends FsRequestPayload {
  const FsRequestPayload_UploadPlan({required this.request}): super._();
  

 final  FsUploadRequest request;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsRequestPayload_UploadPlanCopyWith<FsRequestPayload_UploadPlan> get copyWith => _$FsRequestPayload_UploadPlanCopyWithImpl<FsRequestPayload_UploadPlan>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsRequestPayload_UploadPlan&&(identical(other.request, request) || other.request == request));
}


@override
int get hashCode => Object.hash(runtimeType,request);

@override
String toString() {
  return 'FsRequestPayload.uploadPlan(request: $request)';
}


}

/// @nodoc
abstract mixin class $FsRequestPayload_UploadPlanCopyWith<$Res> implements $FsRequestPayloadCopyWith<$Res> {
  factory $FsRequestPayload_UploadPlanCopyWith(FsRequestPayload_UploadPlan value, $Res Function(FsRequestPayload_UploadPlan) _then) = _$FsRequestPayload_UploadPlanCopyWithImpl;
@useResult
$Res call({
 FsUploadRequest request
});




}
/// @nodoc
class _$FsRequestPayload_UploadPlanCopyWithImpl<$Res>
    implements $FsRequestPayload_UploadPlanCopyWith<$Res> {
  _$FsRequestPayload_UploadPlanCopyWithImpl(this._self, this._then);

  final FsRequestPayload_UploadPlan _self;
  final $Res Function(FsRequestPayload_UploadPlan) _then;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? request = null,}) {
  return _then(FsRequestPayload_UploadPlan(
request: null == request ? _self.request : request // ignore: cast_nullable_to_non_nullable
as FsUploadRequest,
  ));
}


}

/// @nodoc


class FsRequestPayload_UploadWrite extends FsRequestPayload {
  const FsRequestPayload_UploadWrite({required this.request}): super._();
  

 final  FsUploadRequest request;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsRequestPayload_UploadWriteCopyWith<FsRequestPayload_UploadWrite> get copyWith => _$FsRequestPayload_UploadWriteCopyWithImpl<FsRequestPayload_UploadWrite>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsRequestPayload_UploadWrite&&(identical(other.request, request) || other.request == request));
}


@override
int get hashCode => Object.hash(runtimeType,request);

@override
String toString() {
  return 'FsRequestPayload.uploadWrite(request: $request)';
}


}

/// @nodoc
abstract mixin class $FsRequestPayload_UploadWriteCopyWith<$Res> implements $FsRequestPayloadCopyWith<$Res> {
  factory $FsRequestPayload_UploadWriteCopyWith(FsRequestPayload_UploadWrite value, $Res Function(FsRequestPayload_UploadWrite) _then) = _$FsRequestPayload_UploadWriteCopyWithImpl;
@useResult
$Res call({
 FsUploadRequest request
});




}
/// @nodoc
class _$FsRequestPayload_UploadWriteCopyWithImpl<$Res>
    implements $FsRequestPayload_UploadWriteCopyWith<$Res> {
  _$FsRequestPayload_UploadWriteCopyWithImpl(this._self, this._then);

  final FsRequestPayload_UploadWrite _self;
  final $Res Function(FsRequestPayload_UploadWrite) _then;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? request = null,}) {
  return _then(FsRequestPayload_UploadWrite(
request: null == request ? _self.request : request // ignore: cast_nullable_to_non_nullable
as FsUploadRequest,
  ));
}


}

/// @nodoc


class FsRequestPayload_Op extends FsRequestPayload {
  const FsRequestPayload_Op({required this.request}): super._();
  

 final  FsOpRequest request;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsRequestPayload_OpCopyWith<FsRequestPayload_Op> get copyWith => _$FsRequestPayload_OpCopyWithImpl<FsRequestPayload_Op>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsRequestPayload_Op&&(identical(other.request, request) || other.request == request));
}


@override
int get hashCode => Object.hash(runtimeType,request);

@override
String toString() {
  return 'FsRequestPayload.op(request: $request)';
}


}

/// @nodoc
abstract mixin class $FsRequestPayload_OpCopyWith<$Res> implements $FsRequestPayloadCopyWith<$Res> {
  factory $FsRequestPayload_OpCopyWith(FsRequestPayload_Op value, $Res Function(FsRequestPayload_Op) _then) = _$FsRequestPayload_OpCopyWithImpl;
@useResult
$Res call({
 FsOpRequest request
});


$FsOpRequestCopyWith<$Res> get request;

}
/// @nodoc
class _$FsRequestPayload_OpCopyWithImpl<$Res>
    implements $FsRequestPayload_OpCopyWith<$Res> {
  _$FsRequestPayload_OpCopyWithImpl(this._self, this._then);

  final FsRequestPayload_Op _self;
  final $Res Function(FsRequestPayload_Op) _then;

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? request = null,}) {
  return _then(FsRequestPayload_Op(
request: null == request ? _self.request : request // ignore: cast_nullable_to_non_nullable
as FsOpRequest,
  ));
}

/// Create a copy of FsRequestPayload
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FsOpRequestCopyWith<$Res> get request {
  
  return $FsOpRequestCopyWith<$Res>(_self.request, (value) {
    return _then(_self.copyWith(request: value));
  });
}
}

/// @nodoc
mixin _$FsResponse {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsResponse);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'FsResponse()';
}


}

/// @nodoc
class $FsResponseCopyWith<$Res>  {
$FsResponseCopyWith(FsResponse _, $Res Function(FsResponse) __);
}


/// Adds pattern-matching-related methods to [FsResponse].
extension FsResponsePatterns on FsResponse {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FsResponse_Info value)?  info,TResult Function( FsResponse_List value)?  list,TResult Function( FsResponse_Stat value)?  stat,TResult Function( FsResponse_Download value)?  download,TResult Function( FsResponse_UploadTarget value)?  uploadTarget,TResult Function( FsResponse_Done value)?  done,TResult Function( FsResponse_Error value)?  error,TResult Function( FsResponse_Denied value)?  denied,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FsResponse_Info() when info != null:
return info(_that);case FsResponse_List() when list != null:
return list(_that);case FsResponse_Stat() when stat != null:
return stat(_that);case FsResponse_Download() when download != null:
return download(_that);case FsResponse_UploadTarget() when uploadTarget != null:
return uploadTarget(_that);case FsResponse_Done() when done != null:
return done(_that);case FsResponse_Error() when error != null:
return error(_that);case FsResponse_Denied() when denied != null:
return denied(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FsResponse_Info value)  info,required TResult Function( FsResponse_List value)  list,required TResult Function( FsResponse_Stat value)  stat,required TResult Function( FsResponse_Download value)  download,required TResult Function( FsResponse_UploadTarget value)  uploadTarget,required TResult Function( FsResponse_Done value)  done,required TResult Function( FsResponse_Error value)  error,required TResult Function( FsResponse_Denied value)  denied,}){
final _that = this;
switch (_that) {
case FsResponse_Info():
return info(_that);case FsResponse_List():
return list(_that);case FsResponse_Stat():
return stat(_that);case FsResponse_Download():
return download(_that);case FsResponse_UploadTarget():
return uploadTarget(_that);case FsResponse_Done():
return done(_that);case FsResponse_Error():
return error(_that);case FsResponse_Denied():
return denied(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FsResponse_Info value)?  info,TResult? Function( FsResponse_List value)?  list,TResult? Function( FsResponse_Stat value)?  stat,TResult? Function( FsResponse_Download value)?  download,TResult? Function( FsResponse_UploadTarget value)?  uploadTarget,TResult? Function( FsResponse_Done value)?  done,TResult? Function( FsResponse_Error value)?  error,TResult? Function( FsResponse_Denied value)?  denied,}){
final _that = this;
switch (_that) {
case FsResponse_Info() when info != null:
return info(_that);case FsResponse_List() when list != null:
return list(_that);case FsResponse_Stat() when stat != null:
return stat(_that);case FsResponse_Download() when download != null:
return download(_that);case FsResponse_UploadTarget() when uploadTarget != null:
return uploadTarget(_that);case FsResponse_Done() when done != null:
return done(_that);case FsResponse_Error() when error != null:
return error(_that);case FsResponse_Denied() when denied != null:
return denied(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( FsInfoResponse info)?  info,TResult Function( FsListResponse list)?  list,TResult Function( FsStatResponse stat)?  stat,TResult Function( FsContentSource source)?  download,TResult Function( FsUploadTarget target)?  uploadTarget,TResult Function()?  done,TResult Function( FsError error)?  error,TResult Function()?  denied,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FsResponse_Info() when info != null:
return info(_that.info);case FsResponse_List() when list != null:
return list(_that.list);case FsResponse_Stat() when stat != null:
return stat(_that.stat);case FsResponse_Download() when download != null:
return download(_that.source);case FsResponse_UploadTarget() when uploadTarget != null:
return uploadTarget(_that.target);case FsResponse_Done() when done != null:
return done();case FsResponse_Error() when error != null:
return error(_that.error);case FsResponse_Denied() when denied != null:
return denied();case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( FsInfoResponse info)  info,required TResult Function( FsListResponse list)  list,required TResult Function( FsStatResponse stat)  stat,required TResult Function( FsContentSource source)  download,required TResult Function( FsUploadTarget target)  uploadTarget,required TResult Function()  done,required TResult Function( FsError error)  error,required TResult Function()  denied,}) {final _that = this;
switch (_that) {
case FsResponse_Info():
return info(_that.info);case FsResponse_List():
return list(_that.list);case FsResponse_Stat():
return stat(_that.stat);case FsResponse_Download():
return download(_that.source);case FsResponse_UploadTarget():
return uploadTarget(_that.target);case FsResponse_Done():
return done();case FsResponse_Error():
return error(_that.error);case FsResponse_Denied():
return denied();}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( FsInfoResponse info)?  info,TResult? Function( FsListResponse list)?  list,TResult? Function( FsStatResponse stat)?  stat,TResult? Function( FsContentSource source)?  download,TResult? Function( FsUploadTarget target)?  uploadTarget,TResult? Function()?  done,TResult? Function( FsError error)?  error,TResult? Function()?  denied,}) {final _that = this;
switch (_that) {
case FsResponse_Info() when info != null:
return info(_that.info);case FsResponse_List() when list != null:
return list(_that.list);case FsResponse_Stat() when stat != null:
return stat(_that.stat);case FsResponse_Download() when download != null:
return download(_that.source);case FsResponse_UploadTarget() when uploadTarget != null:
return uploadTarget(_that.target);case FsResponse_Done() when done != null:
return done();case FsResponse_Error() when error != null:
return error(_that.error);case FsResponse_Denied() when denied != null:
return denied();case _:
  return null;

}
}

}

/// @nodoc


class FsResponse_Info extends FsResponse {
  const FsResponse_Info({required this.info}): super._();
  

 final  FsInfoResponse info;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsResponse_InfoCopyWith<FsResponse_Info> get copyWith => _$FsResponse_InfoCopyWithImpl<FsResponse_Info>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsResponse_Info&&(identical(other.info, info) || other.info == info));
}


@override
int get hashCode => Object.hash(runtimeType,info);

@override
String toString() {
  return 'FsResponse.info(info: $info)';
}


}

/// @nodoc
abstract mixin class $FsResponse_InfoCopyWith<$Res> implements $FsResponseCopyWith<$Res> {
  factory $FsResponse_InfoCopyWith(FsResponse_Info value, $Res Function(FsResponse_Info) _then) = _$FsResponse_InfoCopyWithImpl;
@useResult
$Res call({
 FsInfoResponse info
});




}
/// @nodoc
class _$FsResponse_InfoCopyWithImpl<$Res>
    implements $FsResponse_InfoCopyWith<$Res> {
  _$FsResponse_InfoCopyWithImpl(this._self, this._then);

  final FsResponse_Info _self;
  final $Res Function(FsResponse_Info) _then;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? info = null,}) {
  return _then(FsResponse_Info(
info: null == info ? _self.info : info // ignore: cast_nullable_to_non_nullable
as FsInfoResponse,
  ));
}


}

/// @nodoc


class FsResponse_List extends FsResponse {
  const FsResponse_List({required this.list}): super._();
  

 final  FsListResponse list;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsResponse_ListCopyWith<FsResponse_List> get copyWith => _$FsResponse_ListCopyWithImpl<FsResponse_List>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsResponse_List&&(identical(other.list, list) || other.list == list));
}


@override
int get hashCode => Object.hash(runtimeType,list);

@override
String toString() {
  return 'FsResponse.list(list: $list)';
}


}

/// @nodoc
abstract mixin class $FsResponse_ListCopyWith<$Res> implements $FsResponseCopyWith<$Res> {
  factory $FsResponse_ListCopyWith(FsResponse_List value, $Res Function(FsResponse_List) _then) = _$FsResponse_ListCopyWithImpl;
@useResult
$Res call({
 FsListResponse list
});




}
/// @nodoc
class _$FsResponse_ListCopyWithImpl<$Res>
    implements $FsResponse_ListCopyWith<$Res> {
  _$FsResponse_ListCopyWithImpl(this._self, this._then);

  final FsResponse_List _self;
  final $Res Function(FsResponse_List) _then;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? list = null,}) {
  return _then(FsResponse_List(
list: null == list ? _self.list : list // ignore: cast_nullable_to_non_nullable
as FsListResponse,
  ));
}


}

/// @nodoc


class FsResponse_Stat extends FsResponse {
  const FsResponse_Stat({required this.stat}): super._();
  

 final  FsStatResponse stat;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsResponse_StatCopyWith<FsResponse_Stat> get copyWith => _$FsResponse_StatCopyWithImpl<FsResponse_Stat>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsResponse_Stat&&(identical(other.stat, stat) || other.stat == stat));
}


@override
int get hashCode => Object.hash(runtimeType,stat);

@override
String toString() {
  return 'FsResponse.stat(stat: $stat)';
}


}

/// @nodoc
abstract mixin class $FsResponse_StatCopyWith<$Res> implements $FsResponseCopyWith<$Res> {
  factory $FsResponse_StatCopyWith(FsResponse_Stat value, $Res Function(FsResponse_Stat) _then) = _$FsResponse_StatCopyWithImpl;
@useResult
$Res call({
 FsStatResponse stat
});




}
/// @nodoc
class _$FsResponse_StatCopyWithImpl<$Res>
    implements $FsResponse_StatCopyWith<$Res> {
  _$FsResponse_StatCopyWithImpl(this._self, this._then);

  final FsResponse_Stat _self;
  final $Res Function(FsResponse_Stat) _then;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? stat = null,}) {
  return _then(FsResponse_Stat(
stat: null == stat ? _self.stat : stat // ignore: cast_nullable_to_non_nullable
as FsStatResponse,
  ));
}


}

/// @nodoc


class FsResponse_Download extends FsResponse {
  const FsResponse_Download({required this.source}): super._();
  

 final  FsContentSource source;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsResponse_DownloadCopyWith<FsResponse_Download> get copyWith => _$FsResponse_DownloadCopyWithImpl<FsResponse_Download>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsResponse_Download&&(identical(other.source, source) || other.source == source));
}


@override
int get hashCode => Object.hash(runtimeType,source);

@override
String toString() {
  return 'FsResponse.download(source: $source)';
}


}

/// @nodoc
abstract mixin class $FsResponse_DownloadCopyWith<$Res> implements $FsResponseCopyWith<$Res> {
  factory $FsResponse_DownloadCopyWith(FsResponse_Download value, $Res Function(FsResponse_Download) _then) = _$FsResponse_DownloadCopyWithImpl;
@useResult
$Res call({
 FsContentSource source
});




}
/// @nodoc
class _$FsResponse_DownloadCopyWithImpl<$Res>
    implements $FsResponse_DownloadCopyWith<$Res> {
  _$FsResponse_DownloadCopyWithImpl(this._self, this._then);

  final FsResponse_Download _self;
  final $Res Function(FsResponse_Download) _then;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? source = null,}) {
  return _then(FsResponse_Download(
source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as FsContentSource,
  ));
}


}

/// @nodoc


class FsResponse_UploadTarget extends FsResponse {
  const FsResponse_UploadTarget({required this.target}): super._();
  

 final  FsUploadTarget target;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsResponse_UploadTargetCopyWith<FsResponse_UploadTarget> get copyWith => _$FsResponse_UploadTargetCopyWithImpl<FsResponse_UploadTarget>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsResponse_UploadTarget&&(identical(other.target, target) || other.target == target));
}


@override
int get hashCode => Object.hash(runtimeType,target);

@override
String toString() {
  return 'FsResponse.uploadTarget(target: $target)';
}


}

/// @nodoc
abstract mixin class $FsResponse_UploadTargetCopyWith<$Res> implements $FsResponseCopyWith<$Res> {
  factory $FsResponse_UploadTargetCopyWith(FsResponse_UploadTarget value, $Res Function(FsResponse_UploadTarget) _then) = _$FsResponse_UploadTargetCopyWithImpl;
@useResult
$Res call({
 FsUploadTarget target
});




}
/// @nodoc
class _$FsResponse_UploadTargetCopyWithImpl<$Res>
    implements $FsResponse_UploadTargetCopyWith<$Res> {
  _$FsResponse_UploadTargetCopyWithImpl(this._self, this._then);

  final FsResponse_UploadTarget _self;
  final $Res Function(FsResponse_UploadTarget) _then;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? target = null,}) {
  return _then(FsResponse_UploadTarget(
target: null == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as FsUploadTarget,
  ));
}


}

/// @nodoc


class FsResponse_Done extends FsResponse {
  const FsResponse_Done(): super._();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsResponse_Done);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'FsResponse.done()';
}


}




/// @nodoc


class FsResponse_Error extends FsResponse {
  const FsResponse_Error({required this.error}): super._();
  

 final  FsError error;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FsResponse_ErrorCopyWith<FsResponse_Error> get copyWith => _$FsResponse_ErrorCopyWithImpl<FsResponse_Error>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsResponse_Error&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode => Object.hash(runtimeType,error);

@override
String toString() {
  return 'FsResponse.error(error: $error)';
}


}

/// @nodoc
abstract mixin class $FsResponse_ErrorCopyWith<$Res> implements $FsResponseCopyWith<$Res> {
  factory $FsResponse_ErrorCopyWith(FsResponse_Error value, $Res Function(FsResponse_Error) _then) = _$FsResponse_ErrorCopyWithImpl;
@useResult
$Res call({
 FsError error
});




}
/// @nodoc
class _$FsResponse_ErrorCopyWithImpl<$Res>
    implements $FsResponse_ErrorCopyWith<$Res> {
  _$FsResponse_ErrorCopyWithImpl(this._self, this._then);

  final FsResponse_Error _self;
  final $Res Function(FsResponse_Error) _then;

/// Create a copy of FsResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? error = null,}) {
  return _then(FsResponse_Error(
error: null == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as FsError,
  ));
}


}

/// @nodoc


class FsResponse_Denied extends FsResponse {
  const FsResponse_Denied(): super._();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FsResponse_Denied);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'FsResponse.denied()';
}


}




/// @nodoc
mixin _$RsFsClientError {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsClientError);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'RsFsClientError()';
}


}

/// @nodoc
class $RsFsClientErrorCopyWith<$Res>  {
$RsFsClientErrorCopyWith(RsFsClientError _, $Res Function(RsFsClientError) __);
}


/// Adds pattern-matching-related methods to [RsFsClientError].
extension RsFsClientErrorPatterns on RsFsClientError {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( RsFsClientError_StatusCode value)?  statusCode,TResult Function( RsFsClientError_Unreachable value)?  unreachable,TResult Function( RsFsClientError_Reqwest value)?  reqwest,TResult Function( RsFsClientError_Json value)?  json,TResult Function( RsFsClientError_Io value)?  io,TResult Function( RsFsClientError_Cancelled value)?  cancelled,TResult Function( RsFsClientError_Other value)?  other,required TResult orElse(),}){
final _that = this;
switch (_that) {
case RsFsClientError_StatusCode() when statusCode != null:
return statusCode(_that);case RsFsClientError_Unreachable() when unreachable != null:
return unreachable(_that);case RsFsClientError_Reqwest() when reqwest != null:
return reqwest(_that);case RsFsClientError_Json() when json != null:
return json(_that);case RsFsClientError_Io() when io != null:
return io(_that);case RsFsClientError_Cancelled() when cancelled != null:
return cancelled(_that);case RsFsClientError_Other() when other != null:
return other(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( RsFsClientError_StatusCode value)  statusCode,required TResult Function( RsFsClientError_Unreachable value)  unreachable,required TResult Function( RsFsClientError_Reqwest value)  reqwest,required TResult Function( RsFsClientError_Json value)  json,required TResult Function( RsFsClientError_Io value)  io,required TResult Function( RsFsClientError_Cancelled value)  cancelled,required TResult Function( RsFsClientError_Other value)  other,}){
final _that = this;
switch (_that) {
case RsFsClientError_StatusCode():
return statusCode(_that);case RsFsClientError_Unreachable():
return unreachable(_that);case RsFsClientError_Reqwest():
return reqwest(_that);case RsFsClientError_Json():
return json(_that);case RsFsClientError_Io():
return io(_that);case RsFsClientError_Cancelled():
return cancelled(_that);case RsFsClientError_Other():
return other(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( RsFsClientError_StatusCode value)?  statusCode,TResult? Function( RsFsClientError_Unreachable value)?  unreachable,TResult? Function( RsFsClientError_Reqwest value)?  reqwest,TResult? Function( RsFsClientError_Json value)?  json,TResult? Function( RsFsClientError_Io value)?  io,TResult? Function( RsFsClientError_Cancelled value)?  cancelled,TResult? Function( RsFsClientError_Other value)?  other,}){
final _that = this;
switch (_that) {
case RsFsClientError_StatusCode() when statusCode != null:
return statusCode(_that);case RsFsClientError_Unreachable() when unreachable != null:
return unreachable(_that);case RsFsClientError_Reqwest() when reqwest != null:
return reqwest(_that);case RsFsClientError_Json() when json != null:
return json(_that);case RsFsClientError_Io() when io != null:
return io(_that);case RsFsClientError_Cancelled() when cancelled != null:
return cancelled(_that);case RsFsClientError_Other() when other != null:
return other(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( int status,  String? message)?  statusCode,TResult Function( String field0)?  unreachable,TResult Function( String field0)?  reqwest,TResult Function( String field0)?  json,TResult Function( String field0)?  io,TResult Function()?  cancelled,TResult Function( String field0)?  other,required TResult orElse(),}) {final _that = this;
switch (_that) {
case RsFsClientError_StatusCode() when statusCode != null:
return statusCode(_that.status,_that.message);case RsFsClientError_Unreachable() when unreachable != null:
return unreachable(_that.field0);case RsFsClientError_Reqwest() when reqwest != null:
return reqwest(_that.field0);case RsFsClientError_Json() when json != null:
return json(_that.field0);case RsFsClientError_Io() when io != null:
return io(_that.field0);case RsFsClientError_Cancelled() when cancelled != null:
return cancelled();case RsFsClientError_Other() when other != null:
return other(_that.field0);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( int status,  String? message)  statusCode,required TResult Function( String field0)  unreachable,required TResult Function( String field0)  reqwest,required TResult Function( String field0)  json,required TResult Function( String field0)  io,required TResult Function()  cancelled,required TResult Function( String field0)  other,}) {final _that = this;
switch (_that) {
case RsFsClientError_StatusCode():
return statusCode(_that.status,_that.message);case RsFsClientError_Unreachable():
return unreachable(_that.field0);case RsFsClientError_Reqwest():
return reqwest(_that.field0);case RsFsClientError_Json():
return json(_that.field0);case RsFsClientError_Io():
return io(_that.field0);case RsFsClientError_Cancelled():
return cancelled();case RsFsClientError_Other():
return other(_that.field0);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( int status,  String? message)?  statusCode,TResult? Function( String field0)?  unreachable,TResult? Function( String field0)?  reqwest,TResult? Function( String field0)?  json,TResult? Function( String field0)?  io,TResult? Function()?  cancelled,TResult? Function( String field0)?  other,}) {final _that = this;
switch (_that) {
case RsFsClientError_StatusCode() when statusCode != null:
return statusCode(_that.status,_that.message);case RsFsClientError_Unreachable() when unreachable != null:
return unreachable(_that.field0);case RsFsClientError_Reqwest() when reqwest != null:
return reqwest(_that.field0);case RsFsClientError_Json() when json != null:
return json(_that.field0);case RsFsClientError_Io() when io != null:
return io(_that.field0);case RsFsClientError_Cancelled() when cancelled != null:
return cancelled();case RsFsClientError_Other() when other != null:
return other(_that.field0);case _:
  return null;

}
}

}

/// @nodoc


class RsFsClientError_StatusCode extends RsFsClientError {
  const RsFsClientError_StatusCode({required this.status, this.message}): super._();
  

 final  int status;
 final  String? message;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RsFsClientError_StatusCodeCopyWith<RsFsClientError_StatusCode> get copyWith => _$RsFsClientError_StatusCodeCopyWithImpl<RsFsClientError_StatusCode>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsClientError_StatusCode&&(identical(other.status, status) || other.status == status)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode => Object.hash(runtimeType,status,message);

@override
String toString() {
  return 'RsFsClientError.statusCode(status: $status, message: $message)';
}


}

/// @nodoc
abstract mixin class $RsFsClientError_StatusCodeCopyWith<$Res> implements $RsFsClientErrorCopyWith<$Res> {
  factory $RsFsClientError_StatusCodeCopyWith(RsFsClientError_StatusCode value, $Res Function(RsFsClientError_StatusCode) _then) = _$RsFsClientError_StatusCodeCopyWithImpl;
@useResult
$Res call({
 int status, String? message
});




}
/// @nodoc
class _$RsFsClientError_StatusCodeCopyWithImpl<$Res>
    implements $RsFsClientError_StatusCodeCopyWith<$Res> {
  _$RsFsClientError_StatusCodeCopyWithImpl(this._self, this._then);

  final RsFsClientError_StatusCode _self;
  final $Res Function(RsFsClientError_StatusCode) _then;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? status = null,Object? message = freezed,}) {
  return _then(RsFsClientError_StatusCode(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as int,message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class RsFsClientError_Unreachable extends RsFsClientError {
  const RsFsClientError_Unreachable(this.field0): super._();
  

 final  String field0;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RsFsClientError_UnreachableCopyWith<RsFsClientError_Unreachable> get copyWith => _$RsFsClientError_UnreachableCopyWithImpl<RsFsClientError_Unreachable>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsClientError_Unreachable&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode => Object.hash(runtimeType,field0);

@override
String toString() {
  return 'RsFsClientError.unreachable(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $RsFsClientError_UnreachableCopyWith<$Res> implements $RsFsClientErrorCopyWith<$Res> {
  factory $RsFsClientError_UnreachableCopyWith(RsFsClientError_Unreachable value, $Res Function(RsFsClientError_Unreachable) _then) = _$RsFsClientError_UnreachableCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$RsFsClientError_UnreachableCopyWithImpl<$Res>
    implements $RsFsClientError_UnreachableCopyWith<$Res> {
  _$RsFsClientError_UnreachableCopyWithImpl(this._self, this._then);

  final RsFsClientError_Unreachable _self;
  final $Res Function(RsFsClientError_Unreachable) _then;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(RsFsClientError_Unreachable(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class RsFsClientError_Reqwest extends RsFsClientError {
  const RsFsClientError_Reqwest(this.field0): super._();
  

 final  String field0;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RsFsClientError_ReqwestCopyWith<RsFsClientError_Reqwest> get copyWith => _$RsFsClientError_ReqwestCopyWithImpl<RsFsClientError_Reqwest>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsClientError_Reqwest&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode => Object.hash(runtimeType,field0);

@override
String toString() {
  return 'RsFsClientError.reqwest(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $RsFsClientError_ReqwestCopyWith<$Res> implements $RsFsClientErrorCopyWith<$Res> {
  factory $RsFsClientError_ReqwestCopyWith(RsFsClientError_Reqwest value, $Res Function(RsFsClientError_Reqwest) _then) = _$RsFsClientError_ReqwestCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$RsFsClientError_ReqwestCopyWithImpl<$Res>
    implements $RsFsClientError_ReqwestCopyWith<$Res> {
  _$RsFsClientError_ReqwestCopyWithImpl(this._self, this._then);

  final RsFsClientError_Reqwest _self;
  final $Res Function(RsFsClientError_Reqwest) _then;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(RsFsClientError_Reqwest(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class RsFsClientError_Json extends RsFsClientError {
  const RsFsClientError_Json(this.field0): super._();
  

 final  String field0;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RsFsClientError_JsonCopyWith<RsFsClientError_Json> get copyWith => _$RsFsClientError_JsonCopyWithImpl<RsFsClientError_Json>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsClientError_Json&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode => Object.hash(runtimeType,field0);

@override
String toString() {
  return 'RsFsClientError.json(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $RsFsClientError_JsonCopyWith<$Res> implements $RsFsClientErrorCopyWith<$Res> {
  factory $RsFsClientError_JsonCopyWith(RsFsClientError_Json value, $Res Function(RsFsClientError_Json) _then) = _$RsFsClientError_JsonCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$RsFsClientError_JsonCopyWithImpl<$Res>
    implements $RsFsClientError_JsonCopyWith<$Res> {
  _$RsFsClientError_JsonCopyWithImpl(this._self, this._then);

  final RsFsClientError_Json _self;
  final $Res Function(RsFsClientError_Json) _then;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(RsFsClientError_Json(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class RsFsClientError_Io extends RsFsClientError {
  const RsFsClientError_Io(this.field0): super._();
  

 final  String field0;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RsFsClientError_IoCopyWith<RsFsClientError_Io> get copyWith => _$RsFsClientError_IoCopyWithImpl<RsFsClientError_Io>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsClientError_Io&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode => Object.hash(runtimeType,field0);

@override
String toString() {
  return 'RsFsClientError.io(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $RsFsClientError_IoCopyWith<$Res> implements $RsFsClientErrorCopyWith<$Res> {
  factory $RsFsClientError_IoCopyWith(RsFsClientError_Io value, $Res Function(RsFsClientError_Io) _then) = _$RsFsClientError_IoCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$RsFsClientError_IoCopyWithImpl<$Res>
    implements $RsFsClientError_IoCopyWith<$Res> {
  _$RsFsClientError_IoCopyWithImpl(this._self, this._then);

  final RsFsClientError_Io _self;
  final $Res Function(RsFsClientError_Io) _then;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(RsFsClientError_Io(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class RsFsClientError_Cancelled extends RsFsClientError {
  const RsFsClientError_Cancelled(): super._();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsClientError_Cancelled);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'RsFsClientError.cancelled()';
}


}




/// @nodoc


class RsFsClientError_Other extends RsFsClientError {
  const RsFsClientError_Other(this.field0): super._();
  

 final  String field0;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RsFsClientError_OtherCopyWith<RsFsClientError_Other> get copyWith => _$RsFsClientError_OtherCopyWithImpl<RsFsClientError_Other>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsClientError_Other&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode => Object.hash(runtimeType,field0);

@override
String toString() {
  return 'RsFsClientError.other(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $RsFsClientError_OtherCopyWith<$Res> implements $RsFsClientErrorCopyWith<$Res> {
  factory $RsFsClientError_OtherCopyWith(RsFsClientError_Other value, $Res Function(RsFsClientError_Other) _then) = _$RsFsClientError_OtherCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$RsFsClientError_OtherCopyWithImpl<$Res>
    implements $RsFsClientError_OtherCopyWith<$Res> {
  _$RsFsClientError_OtherCopyWithImpl(this._self, this._then);

  final RsFsClientError_Other _self;
  final $Res Function(RsFsClientError_Other) _then;

/// Create a copy of RsFsClientError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(RsFsClientError_Other(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$RsFsDownloadEvent {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsDownloadEvent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'RsFsDownloadEvent()';
}


}

/// @nodoc
class $RsFsDownloadEventCopyWith<$Res>  {
$RsFsDownloadEventCopyWith(RsFsDownloadEvent _, $Res Function(RsFsDownloadEvent) __);
}


/// Adds pattern-matching-related methods to [RsFsDownloadEvent].
extension RsFsDownloadEventPatterns on RsFsDownloadEvent {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( RsFsDownloadEvent_Progress value)?  progress,TResult Function( RsFsDownloadEvent_Failed value)?  failed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case RsFsDownloadEvent_Progress() when progress != null:
return progress(_that);case RsFsDownloadEvent_Failed() when failed != null:
return failed(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( RsFsDownloadEvent_Progress value)  progress,required TResult Function( RsFsDownloadEvent_Failed value)  failed,}){
final _that = this;
switch (_that) {
case RsFsDownloadEvent_Progress():
return progress(_that);case RsFsDownloadEvent_Failed():
return failed(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( RsFsDownloadEvent_Progress value)?  progress,TResult? Function( RsFsDownloadEvent_Failed value)?  failed,}){
final _that = this;
switch (_that) {
case RsFsDownloadEvent_Progress() when progress != null:
return progress(_that);case RsFsDownloadEvent_Failed() when failed != null:
return failed(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( double progress)?  progress,TResult Function( RsFsClientError error)?  failed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case RsFsDownloadEvent_Progress() when progress != null:
return progress(_that.progress);case RsFsDownloadEvent_Failed() when failed != null:
return failed(_that.error);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( double progress)  progress,required TResult Function( RsFsClientError error)  failed,}) {final _that = this;
switch (_that) {
case RsFsDownloadEvent_Progress():
return progress(_that.progress);case RsFsDownloadEvent_Failed():
return failed(_that.error);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( double progress)?  progress,TResult? Function( RsFsClientError error)?  failed,}) {final _that = this;
switch (_that) {
case RsFsDownloadEvent_Progress() when progress != null:
return progress(_that.progress);case RsFsDownloadEvent_Failed() when failed != null:
return failed(_that.error);case _:
  return null;

}
}

}

/// @nodoc


class RsFsDownloadEvent_Progress extends RsFsDownloadEvent {
  const RsFsDownloadEvent_Progress({required this.progress}): super._();
  

 final  double progress;

/// Create a copy of RsFsDownloadEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RsFsDownloadEvent_ProgressCopyWith<RsFsDownloadEvent_Progress> get copyWith => _$RsFsDownloadEvent_ProgressCopyWithImpl<RsFsDownloadEvent_Progress>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsDownloadEvent_Progress&&(identical(other.progress, progress) || other.progress == progress));
}


@override
int get hashCode => Object.hash(runtimeType,progress);

@override
String toString() {
  return 'RsFsDownloadEvent.progress(progress: $progress)';
}


}

/// @nodoc
abstract mixin class $RsFsDownloadEvent_ProgressCopyWith<$Res> implements $RsFsDownloadEventCopyWith<$Res> {
  factory $RsFsDownloadEvent_ProgressCopyWith(RsFsDownloadEvent_Progress value, $Res Function(RsFsDownloadEvent_Progress) _then) = _$RsFsDownloadEvent_ProgressCopyWithImpl;
@useResult
$Res call({
 double progress
});




}
/// @nodoc
class _$RsFsDownloadEvent_ProgressCopyWithImpl<$Res>
    implements $RsFsDownloadEvent_ProgressCopyWith<$Res> {
  _$RsFsDownloadEvent_ProgressCopyWithImpl(this._self, this._then);

  final RsFsDownloadEvent_Progress _self;
  final $Res Function(RsFsDownloadEvent_Progress) _then;

/// Create a copy of RsFsDownloadEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? progress = null,}) {
  return _then(RsFsDownloadEvent_Progress(
progress: null == progress ? _self.progress : progress // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc


class RsFsDownloadEvent_Failed extends RsFsDownloadEvent {
  const RsFsDownloadEvent_Failed({required this.error}): super._();
  

 final  RsFsClientError error;

/// Create a copy of RsFsDownloadEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RsFsDownloadEvent_FailedCopyWith<RsFsDownloadEvent_Failed> get copyWith => _$RsFsDownloadEvent_FailedCopyWithImpl<RsFsDownloadEvent_Failed>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsDownloadEvent_Failed&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode => Object.hash(runtimeType,error);

@override
String toString() {
  return 'RsFsDownloadEvent.failed(error: $error)';
}


}

/// @nodoc
abstract mixin class $RsFsDownloadEvent_FailedCopyWith<$Res> implements $RsFsDownloadEventCopyWith<$Res> {
  factory $RsFsDownloadEvent_FailedCopyWith(RsFsDownloadEvent_Failed value, $Res Function(RsFsDownloadEvent_Failed) _then) = _$RsFsDownloadEvent_FailedCopyWithImpl;
@useResult
$Res call({
 RsFsClientError error
});


$RsFsClientErrorCopyWith<$Res> get error;

}
/// @nodoc
class _$RsFsDownloadEvent_FailedCopyWithImpl<$Res>
    implements $RsFsDownloadEvent_FailedCopyWith<$Res> {
  _$RsFsDownloadEvent_FailedCopyWithImpl(this._self, this._then);

  final RsFsDownloadEvent_Failed _self;
  final $Res Function(RsFsDownloadEvent_Failed) _then;

/// Create a copy of RsFsDownloadEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? error = null,}) {
  return _then(RsFsDownloadEvent_Failed(
error: null == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as RsFsClientError,
  ));
}

/// Create a copy of RsFsDownloadEvent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RsFsClientErrorCopyWith<$Res> get error {
  
  return $RsFsClientErrorCopyWith<$Res>(_self.error, (value) {
    return _then(_self.copyWith(error: value));
  });
}
}

/// @nodoc
mixin _$RsFsUploadEvent {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsUploadEvent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'RsFsUploadEvent()';
}


}

/// @nodoc
class $RsFsUploadEventCopyWith<$Res>  {
$RsFsUploadEventCopyWith(RsFsUploadEvent _, $Res Function(RsFsUploadEvent) __);
}


/// Adds pattern-matching-related methods to [RsFsUploadEvent].
extension RsFsUploadEventPatterns on RsFsUploadEvent {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( RsFsUploadEvent_Progress value)?  progress,TResult Function( RsFsUploadEvent_Failed value)?  failed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case RsFsUploadEvent_Progress() when progress != null:
return progress(_that);case RsFsUploadEvent_Failed() when failed != null:
return failed(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( RsFsUploadEvent_Progress value)  progress,required TResult Function( RsFsUploadEvent_Failed value)  failed,}){
final _that = this;
switch (_that) {
case RsFsUploadEvent_Progress():
return progress(_that);case RsFsUploadEvent_Failed():
return failed(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( RsFsUploadEvent_Progress value)?  progress,TResult? Function( RsFsUploadEvent_Failed value)?  failed,}){
final _that = this;
switch (_that) {
case RsFsUploadEvent_Progress() when progress != null:
return progress(_that);case RsFsUploadEvent_Failed() when failed != null:
return failed(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( double progress)?  progress,TResult Function( RsFsClientError error)?  failed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case RsFsUploadEvent_Progress() when progress != null:
return progress(_that.progress);case RsFsUploadEvent_Failed() when failed != null:
return failed(_that.error);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( double progress)  progress,required TResult Function( RsFsClientError error)  failed,}) {final _that = this;
switch (_that) {
case RsFsUploadEvent_Progress():
return progress(_that.progress);case RsFsUploadEvent_Failed():
return failed(_that.error);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( double progress)?  progress,TResult? Function( RsFsClientError error)?  failed,}) {final _that = this;
switch (_that) {
case RsFsUploadEvent_Progress() when progress != null:
return progress(_that.progress);case RsFsUploadEvent_Failed() when failed != null:
return failed(_that.error);case _:
  return null;

}
}

}

/// @nodoc


class RsFsUploadEvent_Progress extends RsFsUploadEvent {
  const RsFsUploadEvent_Progress({required this.progress}): super._();
  

 final  double progress;

/// Create a copy of RsFsUploadEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RsFsUploadEvent_ProgressCopyWith<RsFsUploadEvent_Progress> get copyWith => _$RsFsUploadEvent_ProgressCopyWithImpl<RsFsUploadEvent_Progress>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsUploadEvent_Progress&&(identical(other.progress, progress) || other.progress == progress));
}


@override
int get hashCode => Object.hash(runtimeType,progress);

@override
String toString() {
  return 'RsFsUploadEvent.progress(progress: $progress)';
}


}

/// @nodoc
abstract mixin class $RsFsUploadEvent_ProgressCopyWith<$Res> implements $RsFsUploadEventCopyWith<$Res> {
  factory $RsFsUploadEvent_ProgressCopyWith(RsFsUploadEvent_Progress value, $Res Function(RsFsUploadEvent_Progress) _then) = _$RsFsUploadEvent_ProgressCopyWithImpl;
@useResult
$Res call({
 double progress
});




}
/// @nodoc
class _$RsFsUploadEvent_ProgressCopyWithImpl<$Res>
    implements $RsFsUploadEvent_ProgressCopyWith<$Res> {
  _$RsFsUploadEvent_ProgressCopyWithImpl(this._self, this._then);

  final RsFsUploadEvent_Progress _self;
  final $Res Function(RsFsUploadEvent_Progress) _then;

/// Create a copy of RsFsUploadEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? progress = null,}) {
  return _then(RsFsUploadEvent_Progress(
progress: null == progress ? _self.progress : progress // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc


class RsFsUploadEvent_Failed extends RsFsUploadEvent {
  const RsFsUploadEvent_Failed({required this.error}): super._();
  

 final  RsFsClientError error;

/// Create a copy of RsFsUploadEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RsFsUploadEvent_FailedCopyWith<RsFsUploadEvent_Failed> get copyWith => _$RsFsUploadEvent_FailedCopyWithImpl<RsFsUploadEvent_Failed>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RsFsUploadEvent_Failed&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode => Object.hash(runtimeType,error);

@override
String toString() {
  return 'RsFsUploadEvent.failed(error: $error)';
}


}

/// @nodoc
abstract mixin class $RsFsUploadEvent_FailedCopyWith<$Res> implements $RsFsUploadEventCopyWith<$Res> {
  factory $RsFsUploadEvent_FailedCopyWith(RsFsUploadEvent_Failed value, $Res Function(RsFsUploadEvent_Failed) _then) = _$RsFsUploadEvent_FailedCopyWithImpl;
@useResult
$Res call({
 RsFsClientError error
});


$RsFsClientErrorCopyWith<$Res> get error;

}
/// @nodoc
class _$RsFsUploadEvent_FailedCopyWithImpl<$Res>
    implements $RsFsUploadEvent_FailedCopyWith<$Res> {
  _$RsFsUploadEvent_FailedCopyWithImpl(this._self, this._then);

  final RsFsUploadEvent_Failed _self;
  final $Res Function(RsFsUploadEvent_Failed) _then;

/// Create a copy of RsFsUploadEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? error = null,}) {
  return _then(RsFsUploadEvent_Failed(
error: null == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as RsFsClientError,
  ));
}

/// Create a copy of RsFsUploadEvent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RsFsClientErrorCopyWith<$Res> get error {
  
  return $RsFsClientErrorCopyWith<$Res>(_self.error, (value) {
    return _then(_self.copyWith(error: value));
  });
}
}

// dart format on
