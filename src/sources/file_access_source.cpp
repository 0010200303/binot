#include "sources/file_access_source.hpp"

#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/core/class_db.hpp>

using namespace binot;

FileAccessSource::FileAccessSource(
  const godot::Ref<godot::FileAccess>& _file
) : file(_file) { /* empty */ }

bool FileAccessSource::is_valid() const {
  return this->is_open();
}

int64_t FileAccessSource::read(uint8_t* dst, const int64_t max_bytes) {
  if (this->file.is_null() || this->file->is_open() == false)
    return -1;
  if (max_bytes <= 0)
    return 0;

  const uint64_t read_count = this->file->get_buffer(
    dst, static_cast<uint64_t>(max_bytes)
  );
  const godot::Error error = this->file->get_error();
  if (error != godot::OK && error != godot::ERR_FILE_EOF)
    return -1;
  return static_cast<int64_t>(read_count);
}

bool FileAccessSource::seek(const int64_t position) {
  if (this->file.is_null() || this->file->is_open() == false || position < 0)
    return false;

  this->file->seek(static_cast<uint64_t>(position));
  return this->file->get_position() == static_cast<uint64_t>(position);
}

int64_t FileAccessSource::tell() const {
  if (this->file.is_null() || this->file->is_open() == false)
    return -1;
  return static_cast<int64_t>(this->file->get_position());
}

int64_t FileAccessSource::get_length() const {
  if (this->file.is_null() || this->file->is_open() == false)
    return -1;
  if (this->length_cached == false) {
    this->cached_length = static_cast<int64_t>(this->file->get_length());
    this->length_cached = true;
  }
  return this->cached_length;
}

void FileAccessSource::close() {
  if (this->file.is_valid())
    this->file->close();
}

bool FileAccessSource::is_open() const {
  return this->file.is_valid() && this->file->is_open();
}

godot::Ref<godot::FileAccess> FileAccessSource::get_file() const {
  return this->file;
}

void FileAccessSource::set_file(const godot::Ref<godot::FileAccess>& _file) {
  this->file = _file;
  this->cached_length = -1;
  this->length_cached = false;
}

godot::Ref<FileAccessSource> FileAccessSource::create(
  const godot::Ref<godot::FileAccess>& _file
) {
  return godot::Ref<FileAccessSource>(memnew(FileAccessSource(_file)));
}

godot::Ref<FileAccessSource> FileAccessSource::open(
  const godot::String& path,
  godot::FileAccess::ModeFlags mode
) {
  godot::Ref<godot::FileAccess> file = godot::FileAccess::open(path, mode);
  if (file.is_null())
    return godot::Ref<FileAccessSource>();

  return godot::Ref<FileAccessSource>(memnew(FileAccessSource(file)));
}

void FileAccessSource::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  ClassDB::bind_method(D_METHOD("is_open"), &FileAccessSource::is_open);
  ClassDB::bind_method(D_METHOD("get_file"), &FileAccessSource::get_file);
  ClassDB::bind_method(
    D_METHOD("set_file", "file"), &FileAccessSource::set_file
  );

  ClassDB::bind_static_method(
    get_class_static(),
    D_METHOD("create", "file"),
    &FileAccessSource::create
  );

  ClassDB::bind_static_method(
    get_class_static(),
    D_METHOD("open", "path", "mode"),
    &FileAccessSource::open,
    static_cast<int64_t>(godot::FileAccess::READ)
  );
}
