module SU_MCP
  module Bim
    # Read fresh every time: the owner can drag a route between two runs, and a
    # cached length would price the old model. Unlabelled routes get their own
    # row — a wrong number is visible, an omitted pipe is not.
    module Schedule
      def self.build(model)
        rows = {}
        unlabelled = { "routes" => 0, "metres" => 0.0 }
        storeys = Storey.all(model)

        Route.each(model).each do |group, transform|
          metres = Route.metres(group, transform: transform)
          label  = Label.read(group)

          if label.nil?
            unlabelled["routes"] += 1
            unlabelled["metres"] += metres
            next
          end

          key = [label[:system], label[:diameter_mm], Storey.of_route(model, group, storeys, transform: transform), label[:material]]
          row = rows[key] ||= {
            "system" => key[0], "diameter_mm" => key[1], "storey" => key[2],
            "material" => key[3], "metres" => 0.0, "joints" => 0, "routes" => 0
          }
          row["metres"] += metres
          row["joints"] += Route.turns(group, transform: transform)
          row["routes"] += 1
        end

        sorted = rows.values.sort_by { |r| [r["system"], r["diameter_mm"], r["storey"], r["material"]] }
        total  = (sorted.sum { |r| r["metres"] } + unlabelled["metres"]).round(2)
        unlabelled["metres"] = unlabelled["metres"].round(2)
        sorted.each { |row| row["metres"] = row["metres"].round(2) }

        { rows: sorted, unlabelled: unlabelled, total_metres: total }
      end
    end
  end
end
