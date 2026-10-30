#ifndef BINOT_SINKS_STREAM_PEER_SINK_HPP
#define BINOT_SINKS_STREAM_PEER_SINK_HPP

#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/stream_peer.hpp>

#include "sinks/sink.hpp"

namespace binot {
  // abstraction over any godot::StreamPeer (StreamPeerTCP, StreamPeerUDP, ...)
  // for packed based peers (MultiplayerPeer) use MemorySink and send get_data()
  // as a single packet instead
  class StreamPeerSink : public Sink {
    GDCLASS(StreamPeerSink, Sink)

    private:
      godot::Ref<godot::StreamPeer> peer;

    protected:
      static void _bind_methods();

    public:
      StreamPeerSink() = default;
      explicit StreamPeerSink(const godot::Ref<godot::StreamPeer>& _peer);

      bool write(const uint8_t* _data, const size_t _size) override;
      bool flush() override;
      void close() override;

      bool is_valid() const override;

      godot::Ref<godot::StreamPeer> get_peer() const;
      void set_peer(const godot::Ref<godot::StreamPeer>& _peer);

      static godot::Ref<StreamPeerSink> create(
        const godot::Ref<godot::StreamPeer>& _peer
      );
  };
}

#endif // BINOT_SINKS_STREAM_PEER_SINK_HPP
