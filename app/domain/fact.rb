class Fact < RubyEventStore::Event
  def self.strict(data:, metadata: {})
    schema = const_get(:SCHEMA)
    missing_keys = schema.keys - data.keys
    raise ArgumentError, "Missing keys: #{missing_keys.join(', ')}" if missing_keys.any?

    schema.each do |key, expected_type|
      value = data[key]
      unless value.is_a?(expected_type)
        raise ArgumentError, "Invalid type for #{key}: expected #{expected_type}, got #{value.class}"
      end
    end

    new(data: data, metadata: metadata)
  end

  def stream_names
    raise NotImplementedError, "#{self.class} must define #stream_names"
  end
end