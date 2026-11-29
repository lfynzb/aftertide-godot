extends RefCounted
## Windows rename removes an existing destination before moving the replacement.
## Keep a verified rollback and transaction record across that gap. A replacement
## becomes committed only when the destination contains the complete new bytes.
## Unpublished candidates are never promoted by recovery. POSIX uses atomic rename.
var windows_semantics:bool=OS.get_name()=="Windows"

func _paths(path:String)->Dictionary:
	return {"next":path+".save40.next","old":path+".save40.rollback","tx":path+".save40.transaction","manifest":path+".save40.manifest","restore":path+".save40.restore"}
func _hash(bytes:PackedByteArray)->String:
	var hashing=HashingContext.new();hashing.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():hashing.update(bytes)
	return hashing.finish().hex_encode()
func _read_bytes(path:String)->PackedByteArray:
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null:return PackedByteArray()
	var bytes:PackedByteArray=file.get_buffer(file.get_length());file.close();return bytes
func _write_bytes(path:String,bytes:PackedByteArray)->bool:
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_buffer(bytes);file.flush();var result:int=file.get_error();file.close()
	return result==OK and _read_bytes(path)==bytes
func _replace(source:String,target:String)->Error:return DirAccess.rename_absolute(source,target)
func _remove(path:String)->void:
	if FileAccess.file_exists(path):DirAccess.remove_absolute(path)
func _checkpoint(_stage:String)->bool:return true # Overridden only by crash-injection tests.
func _unsafe(path:String)->bool:
	if DirAccess.dir_exists_absolute(path):return true
	var parent=DirAccess.open(path.get_base_dir())
	return parent!=null and parent.is_link(path.get_file())
func _cleanup(paths:Dictionary)->void:
	# Remove the authority record first. Remaining orphan copies cannot roll back
	# a later committed save. Failure to clean up does not undo a committed write.
	_remove(paths.tx)
	if FileAccess.file_exists(paths.tx):return
	for key in ["old","next","restore","manifest"]:_remove(paths[key])
func _error(message:String)->Dictionary:return {"ok":false,"message":message,"exists":false}
func recover(path:String)->Dictionary:
	if path.is_empty():return _error("存档位置为空。")
	var paths:Dictionary=_paths(path)
	for candidate in [path,paths.next,paths.old,paths.tx,paths.restore,paths.manifest]:
		if _unsafe(candidate):return _error("存档位置被目录或链接占用，未修改文件。")
	var exists:bool=FileAccess.file_exists(path)
	if not FileAccess.file_exists(paths.tx):
		if not exists and (FileAccess.file_exists(paths.old) or FileAccess.file_exists(paths.next) or FileAccess.file_exists(paths.restore) or FileAccess.file_exists(paths.manifest)):
			var interrupted:Dictionary=_error("存在未完成的存档文件，已阻止重新导入旧旅程。")
			interrupted.initial_uncommitted=not FileAccess.file_exists(paths.old) and not FileAccess.file_exists(paths.restore)
			return interrupted
		return {"ok":true,"exists":exists,"message":""}
	var parser=JSON.new()
	var record=parser.data if parser.parse(_read_bytes(paths.tx).get_string_from_utf8())==OK else null
	if not record is Dictionary or record.get("version")!=1 or record.get("path")!=ProjectSettings.globalize_path(path) or not record.get("had_old") is bool:
		return _error("存档事务记录损坏，未恢复旧副本。")
	for key in ["old_hash","new_hash"]:
		if not record.get(key) is String or str(record[key]).length()!=64:return _error("存档事务校验信息损坏。")
	if exists:
		var digest:String=_hash(_read_bytes(path))
		if digest!=record.new_hash and (not record.had_old or digest!=record.old_hash):return _error("存档与事务记录不一致，未覆盖当前文件。")
		_cleanup(paths)
		return {"ok":true,"exists":true,"committed":digest==record.new_hash,"message":""}
	if not record.had_old:
		if FileAccess.file_exists(paths.old):return _error("首次保存事务含有不一致的恢复副本，未修改文件。")
		var result:Dictionary=_error("首次保存未完成，已阻止重新导入旧旅程。")
		result.initial_uncommitted=true
		return result
	if not FileAccess.file_exists(paths.old):return _error("存档恢复副本缺失，未导入旧旅程。")
	var original:PackedByteArray=_read_bytes(paths.old)
	if _hash(original)!=record.old_hash:return _error("存档恢复副本校验失败，未覆盖任何文件。")
	if not _write_bytes(paths.restore,original):return _error("存档恢复写入失败，恢复副本已保留。")
	if _replace(paths.restore,path)!=OK or _read_bytes(path)!=original:return _error("存档恢复未完成，恢复副本已保留。")
	_cleanup(paths)
	return {"ok":true,"exists":true,"recovered":true,"message":""}
func write_json(path:String,data:Dictionary)->bool:return write_bytes(path,JSON.stringify(data).to_utf8_buffer())
func write_bytes(path:String,bytes:PackedByteArray)->bool:
	var recovered:Dictionary=recover(path)
	var paths:Dictionary=_paths(path)
	if not recovered.ok:
		# Only an explicit save may retry a verified first save. Reads/migration
		# always retain this marker and never silently fall back to 3.3.
		if not recovered.get("initial_uncommitted",false):return false
		_cleanup(paths)
		if FileAccess.file_exists(paths.tx):return false
	# A previous committed transaction whose cleanup is denied must not have its
	# rollback/manifest overwritten by a new generation.
	if FileAccess.file_exists(paths.tx):return false
	if not windows_semantics:
		var temporary:String=path+".tmp"
		if _unsafe(temporary) or not _write_bytes(temporary,bytes):return false
		return _replace(temporary,path)==OK
	if not _write_bytes(paths.next,bytes):return false
	if not _checkpoint("candidate_written"):return false
	var had_old:bool=FileAccess.file_exists(path)
	var original:PackedByteArray=PackedByteArray()
	if had_old:
		var reader=FileAccess.open(path,FileAccess.READ)
		if reader==null:return false
		var length:int=reader.get_length();original=reader.get_buffer(length);var read_error:int=reader.get_error();reader.close()
		if original.size()!=length or read_error not in [OK,ERR_FILE_EOF]:return false
	if had_old and not _write_bytes(paths.old,original):return false
	if not had_old:_remove(paths.old)
	var record:Dictionary={"version":1,"path":ProjectSettings.globalize_path(path),"had_old":had_old,"old_hash":_hash(original),"new_hash":_hash(bytes)}
	if not _write_bytes(paths.manifest,JSON.stringify(record).to_utf8_buffer()):return false
	if _replace(paths.manifest,paths.tx)!=OK:return false
	if not _checkpoint("prepared"):return false
	var moved:Error=_replace(paths.next,path)
	if not _checkpoint("replaced"):return false
	# Candidate bytes were verified before publishing. A successful OS move is
	# the commit point, even if antivirus temporarily denies subsequent reads.
	if moved==OK or (FileAccess.file_exists(path) and _read_bytes(path)==bytes):
		_cleanup(paths)
		return true
	# On a normal failure restore the original immediately. If that also fails,
	# the verified transaction remains available to the next read/startup.
	var restoration:Dictionary=recover(path)
	return bool(restoration.get("committed",false))
