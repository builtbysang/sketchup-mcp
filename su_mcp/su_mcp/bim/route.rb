module SU_MCP
  module Bim
    MM_PER_INCH = 25.4
    ROUTE_NAME  = "MEP Route".freeze

    # A centreline route is the ONLY source of a pipe's length. The extruded
    # solid is a picture: a bend, a joined run or a pipe cut by a wall all make
    # a solid report a wrong length, and the schedule cannot show that.
    module Route
      DICT = "SU_MCP_MEP".freeze
      KIND_KEY = "entity_kind".freeze
      KIND = "route".freeze

      def self.create(model, points_mm)
        raise "A route needs at least two points" if points_mm.nil? || points_mm.length < 2

        pts = points_mm.map do |p|
          Geom::Point3d.new(p[0] / MM_PER_INCH, p[1] / MM_PER_INCH, p[2] / MM_PER_INCH)
        end
        group = model.entities.add_group
        group.entities.add_edges(pts)
        group.name = ROUTE_NAME
        group.set_attribute(DICT, KIND_KEY, KIND)
        group
      end

      # Edge#start / #end are vertices, not points: the point is one hop further.
      def self.segments(group, transform: nil)
        transform ||= group.respond_to?(:transformation) ? group.transformation : nil
        group.entities.grep(Sketchup::Edge).map do |e|
          points = [e.start.position, e.end.position]
          transform ? points.map { |point| point.transform(transform) } : points
        end
      end

      def self.length_inches(group, transform: nil)
        segments(group, transform: transform).sum { |a, b| a.distance(b) }
      end

      def self.metres(group, transform: nil)
        length_inches(group, transform: transform) * 0.0254
      end

      # A joint is a direction change between consecutive segments. Colinear
      # segments are one straight run and cost no fitting.
      def self.turns(group, transform: nil)
        dirs = segments(group, transform: transform).map { |a, b| unit(a, b) }
        dirs.each_cons(2).count { |u, v| !colinear?(u, v) }
      end

      def self.all(model)
        routes = []
        each(model) { |group, _transform| routes << group }
        routes
      end

      # SketchUp's active edit context has its own transformation semantics;
      # callers traversing the whole model should use this method so every
      # nested route is measured with the transform from that same pass.
      def self.each(model)
        return enum_for(:each, model) unless block_given?

        identity = defined?(Geom::Transformation) ? Geom::Transformation.new : nil
        walk(model.entities, identity) { |group, transform| yield group, transform }
      end

      def self.route?(group)
        marker = group.get_attribute(DICT, KIND_KEY, nil)
        marker == KIND || (marker.nil? && group.name == ROUTE_NAME)
      end

      def self.id(group)
        stable = group.respond_to?(:persistent_id) ? group.persistent_id : group.entityID
        "route-#{stable}"
      end

      def self.walk(entities, parent_transform, &block)
        entities.grep(Sketchup::Group).each do |group|
          local = group.respond_to?(:transformation) ? group.transformation : nil
          world = parent_transform && local ? parent_transform * local : (local || parent_transform)
          if route?(group)
            block.call(group, world)
          end
          walk(group.entities, world, &block)
        end
      end

      def self.unit(a, b)
        d = [b.x - a.x, b.y - a.y, b.z - a.z]
        m = Math.sqrt(d.sum { |c| c * c })
        m.zero? ? [0.0, 0.0, 0.0] : d.map { |c| c / m }
      end

      def self.colinear?(u, v)
        u.zip(v).sum { |a, b| a * b } > 0.9999
      end
    end
  end
end
