#include "sinks/file_access_sink.hpp"

#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/core/class_db.hpp>

using namespace binot;

FileAccessSink::FileAccessSink(const godot::Ref<godot::FileAccess>& _file)
  : file(_file) { /* emtpy */ }

bool FileAccessSink::write(const uint8_t* _data, const size_t _size) {
  if (this->file.is_null() || this->file->is_open() == false)
    return false;

  if (_size == 0)
    return true;

  this->file->store_buffer(_data, static_cast<uint64_t>(_size));
  return this->file->get_error() == godot::OK;
}

bool FileAccessSink::flush() {
  if (this->file.is_null())
    return false;

  if (this->file->is_open() == false)
    return true;

  this->file->flush();
  return this->file->get_error() == godot::OK;
}

void FileAccessSink::close() {
  if (this->file.is_valid())
    this->file->close();
}

bool FileAccessSink::is_open() const {
  return this->file.is_valid() && this->file->is_open();
}

bool FileAccessSink::is_valid() const {
  return this->is_open();
}

godot::Ref<godot::FileAccess> FileAccessSink::get_file() const {
  return this->file;
}

void FileAccessSink::set_file(const godot::Ref<godot::FileAccess>& _file) {
  this->file = _file;
}

godot::Ref<FileAccessSink> FileAccessSink::create(
  const godot::Ref<godot::FileAccess>& _file
) {
  return godot::Ref<FileAccessSink>(memnew(FileAccessSink(_file)));
}

godot::Ref<FileAccessSink> FileAccessSink::open(
  const godot::String& path,
  godot::FileAccess::ModeFlags mode
) {
  godot::Ref<godot::FileAccess> file = godot::FileAccess::open(path, mode);
  if (file.is_null())
    return godot::Ref<FileAccessSink>();

  return godot::Ref<FileAccessSink>(memnew(FileAccessSink(file)));
}

void FileAccessSink::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  ClassDB::bind_method(D_METHOD("is_open"), &FileAccessSink::is_open);
  ClassDB::bind_method(D_METHOD("get_file"), &FileAccessSink::get_file);
  ClassDB::bind_method(D_METHOD("set_file", "file"), &FileAccessSink::set_file);

  ClassDB::bind_static_method(
    FileAccessSink::get_class_static(),
    D_METHOD("create", "file"),
    &FileAccessSink::create
  );

  ClassDB::bind_static_method(
    FileAccessSink::get_class_static(),
    D_METHOD("open", "path", "mode"),
    &FileAccessSink::open,
    static_cast<int64_t>(godot::FileAccess::WRITE)
  );
}
