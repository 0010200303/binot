#ifndef BINOT_SINKS_FILE_ACCESS_SINK_HPP
#define BINOT_SINKS_FILE_ACCESS_SINK_HPP

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/string.hpp>

#include "sinks/sink.hpp"

namespace binot {
  // uses default godot::FileAccess
  // can also handle a FileAccess to network or an encrypted backend
  class FileAccessSink : public Sink {
    GDCLASS(FileAccessSink, Sink)

    private:
      godot::Ref<godot::FileAccess> file;

    protected:
      static void _bind_methods();

    public:
      FileAccessSink() = default;
      explicit FileAccessSink(const godot::Ref<godot::FileAccess>& _file);

      bool write(const uint8_t* _data, const size_t _size) override;
      bool flush() override;
      void close() override;

      bool is_valid() const override;
      bool is_open() const;

      godot::Ref<godot::FileAccess> get_file() const;
      void set_file(const godot::Ref<godot::FileAccess>& _file);

      static godot::Ref<FileAccessSink> create(
        const godot::Ref<godot::FileAccess>& _file
      );

      static godot::Ref<FileAccessSink> open(
        const godot::String& path,
        godot::FileAccess::ModeFlags mode = godot::FileAccess::WRITE
      );
  };
}

#endif // BINOT_SINKS_FILE_ACCESS_SINK_HPP
