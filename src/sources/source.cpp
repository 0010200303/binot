#include "sources/source.hpp"

#include <godot_cpp/core/class_db.hpp>

using namespace binot;

bool Source::is_valid() const {
  return true;
}

bool Source::seek(const int64_t position) {
  (void)position;
  return false;
}

int64_t Source::tell() const {
  return -1;
}

int64_t Source::get_length() const {
  return -1;
}

void Source::close() { /* empty */ }

godot::PackedByteArray Source::read_bytes(const int64_t count) {
  if (count <= 0)
    return godot::PackedByteArray();

  godot::PackedByteArray out;
  if (out.resize(count) != godot::OK)
    return godot::PackedByteArray();

  const int64_t read_count = this->read(out.ptrw(), count);
  if (read_count < 0) {
    out.clear();
    return out;
  }

  if (read_count != count)
    out.resize(read_count);
  return out;
}

int64_t Source::get_remaining() const {
  const int64_t length = this->get_length();
  const int64_t position = this->tell();
  if (length < 0 || position < 0)
    return -1;
  return length - position;
}

void Source::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  ClassDB::bind_method(D_METHOD("is_valid"), &Source::is_valid);
  ClassDB::bind_method(D_METHOD("seek", "position"), &Source::seek);
  ClassDB::bind_method(D_METHOD("tell"), &Source::tell);
  ClassDB::bind_method(D_METHOD("get_length"), &Source::get_length);
  ClassDB::bind_method(D_METHOD("get_remaining"), &Source::get_remaining);
  ClassDB::bind_method(D_METHOD("read_bytes", "count"), &Source::read_bytes);
  ClassDB::bind_method(D_METHOD("close"), &Source::close);
}
