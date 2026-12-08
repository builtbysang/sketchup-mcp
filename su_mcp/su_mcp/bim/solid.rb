module SU_MCP
  module Bim
    # Looks only. Nothing in the schedule reads this group, which is why it can
    # be deleted and rebuilt at will without a number moving.
    module Solid
      NAME = "MEP Pipe".freeze
      DICT = Route::DICT
      KIND_KEY = Route::KIND_KEY
      KIND = "solid".freeze
      ROUTE_ID_KEY = "source_route_id".freeze
      FINGERPRINT_KEY = "source_fingerprint".freeze
      TRANSFORM_KEY = "built_transform".freeze

      def self.build(model, route_group, transform: nil)
        label = Label.read(route_group)
        raise "Cannot extrude without a diameter: label the route first" if label.nil? || label[:diameter_mm].to_f <= 0

        radius = (label[:diameter_mm].to_f / 2) / MM_PER_INCH
        group  = model.entities.add_group
        Route.segments(route_group, transform: transform).each do |a, b|
          length = a.distance(b)
          next if length <= 0

          circle = group.entities.add_circle(a, direction(a, b), radius, 12)
          face   = group.entities.add_face(circle)
          next unless face

          # The face normal follows the circle normal, so a negative pull would
          # extrude away from b and leave the pipe on the wrong side.
          face.pushpull(face.normal.dot(direction(a, b)) < 0 ? -length : length)
        end
        group.name = NAME
        group.set_attribute(DICT, KIND_KEY, KIND)
        group.set_attribute(DICT, ROUTE_ID_KEY, Route.id(route_group))
        group.set_attribute(DICT, FINGERPRINT_KEY, fingerprint(route_group, label, transform: transform))
        group.set_attribute(DICT, TRANSFORM_KEY, transform_fingerprint(group))
        group
      end

      def self.rebuild_all(model)
        routes = Route.each(model).select { |route, _transform| Label.labelled?(route) }
        existing = all(model).group_by { |solid| solid.get_attribute(DICT, ROUTE_ID_KEY, nil) }

        routes.each do |route, transform|
          route_id = Route.id(route)
          label = Label.read(route)
          fingerprint = fingerprint(route, label, transform: transform)
          matches = existing.delete(route_id) || []
          keep = matches.find do |solid|
            solid.get_attribute(DICT, FINGERPRINT_KEY, nil) == fingerprint &&
              solid.get_attribute(DICT, TRANSFORM_KEY, nil) == transform_fingerprint(solid)
          end
          (keep ? matches - [keep] : matches).each(&:erase!)
          build(model, route, transform: transform) unless keep
        end
        existing.values.flatten.each(&:erase!)
        routes.length
      end

      def self.all(model)
        model.entities.grep(Sketchup::Group).select do |group|
          marker = group.get_attribute(DICT, KIND_KEY, nil)
          marker == KIND || (marker.nil? && group.name == NAME)
        end
      end

      def self.fingerprint(route, label, transform: nil)
        coordinates = Route.segments(route, transform: transform).flatten.flat_map { |point| [point.x, point.y, point.z] }
        ([label[:diameter_mm]] + coordinates).map { |value| format("%.8f", value) }.join("|")
      end

      def self.transform_fingerprint(group)
        transform = group.respond_to?(:transformation) ? group.transformation : nil
        transform && transform.respond_to?(:to_a) ? transform.to_a.map { |v| format("%.8f", v) }.join("|") : "identity"
      end

      def self.direction(a, b)
        Geom::Vector3d.new(b.x - a.x, b.y - a.y, b.z - a.z)
      end
    end
  end
end
