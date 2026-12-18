#include "sources/stream_peer_source.hpp"

#include <algorithm>
#include <cstring>
#include <limits>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

using namespace binot;

StreamPeerSource::StreamPeerSource(const godot::Ref<godot::StreamPeer>& _peer)
  : peer(_peer) { /* empty */ }

bool StreamPeerSource::is_valid() const {
  return this->peer.is_valid();
}

int64_t StreamPeerSource::read(uint8_t* dst, const int64_t max_bytes) {
  if (this->peer.is_null())
    return -1;
  if (max_bytes <= 0)
    return 0;

  const int64_t requested = std::min<int64_t>(
    max_bytes,
    static_cast<int64_t>(std::numeric_limits<int32_t>::max())
  );

  const godot::Array result = this->peer->get_partial_data(
    static_cast<int32_t>(requested)
  );
  if (result.size() < 2)
    return -1;

  if (static_cast<godot::Error>(static_cast<int>(result[0])) != godot::OK)
    return -1;

  const godot::PackedByteArray chunk = result[1];
  const int64_t count = chunk.size();
  if (count > 0 && dst != nullptr)
    std::memcpy(dst, chunk.ptr(), static_cast<size_t>(count));
  return count;
}

bool StreamPeerSource::seek(const int64_t position) {
  (void)position;
  return false;
}

int64_t StreamPeerSource::tell() const {
  return -1;
}

int64_t StreamPeerSource::get_length() const {
  return -1;
}

void StreamPeerSource::close() { /* connection is owned by the caller */ }

int64_t StreamPeerSource::get_available_bytes() const {
  if (this->peer.is_null())
    return -1;
  return static_cast<int64_t>(this->peer->get_available_bytes());
}

godot::Ref<godot::StreamPeer> StreamPeerSource::get_peer() const {
  return this->peer;
}

void StreamPeerSource::set_peer(const godot::Ref<godot::StreamPeer>& _peer) {
  this->peer = _peer;
}

godot::Ref<StreamPeerSource> StreamPeerSource::create(
  const godot::Ref<godot::StreamPeer>& _peer
) {
  return godot::Ref<StreamPeerSource>(memnew(StreamPeerSource(_peer)));
}

void StreamPeerSource::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  ClassDB::bind_method(
    D_METHOD("get_available_bytes"), &StreamPeerSource::get_available_bytes
  );
  ClassDB::bind_method(D_METHOD("get_peer"), &StreamPeerSource::get_peer);
  ClassDB::bind_method(
    D_METHOD("set_peer", "peer"), &StreamPeerSource::set_peer
  );

  ClassDB::bind_static_method(
    get_class_static(),
    D_METHOD("create", "peer"),
    &StreamPeerSource::create
  );
}
