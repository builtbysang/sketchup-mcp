$LOAD_PATH.unshift(File.expand_path('stubs', __dir__))
require 'sketchup'
load File.expand_path('../su_mcp/su_mcp/main.rb', __dir__)

def assert(message, condition)
  raise message unless condition
  puts "PASS #{message}"
end

schedule = SU_MCP.open_dialog(:schedule)
routes = SU_MCP.open_dialog(:routes)
UI.tick!
schedule.invoke('measure')
assert('measure creates a snapshot', schedule.last_state['schedule'].is_a?(Hash))
model = Sketchup.active_model
route = SU_MCP::Bim::Route.create(model, [[0, 0, 0], [1000, 0, 0]])
observer = SU_MCP.instance_variable_get(:@model_observer)
observer.onTransactionCommit(model)
observer.onTransactionUndo(model)
observer.onTransactionRedo(model)
before = routes.scripts.length
UI.tick!
assert('transaction notifications coalesce into one refresh', routes.scripts.length == before + 1)
assert('model changes invalidate old schedule', schedule.last_state['schedule'].nil?)
assert('new route appears in open panel', routes.last_state['routes'].any? { |row| row['id'] == route.entityID })

before = routes.scripts.length
routes.invoke('pick', route.entityID)
assert('selection does not rescan and push all routes', routes.scripts.length == before)

schedule.invoke('measure')
SU_MCP.instance_variable_set(:@exported, '/tmp/old-model.csv')
other = Sketchup::Model.new
Sketchup.instance_variable_set(:@model, other)
SU_MCP.instance_variable_get(:@app_observer).onActivateModel(other)
UI.tick!
assert('switching models clears exported path', schedule.last_state['exported'].nil?)
assert('switching models clears schedule', schedule.last_state['schedule'].nil?)
assert('switching models replaces routes', routes.last_state['routes'].empty?)

server = SU_MCP.instance_variable_get(:@server)
5.times { other.entities.add_group }
page1 = server.send(:get_scene_info, { 'limit' => 2 })
page2 = server.send(:get_scene_info, { 'limit' => 2, 'offset' => page1[:next_offset] })
page3 = server.send(:get_scene_info, { 'limit' => 2, 'offset' => page2[:next_offset] })
ids = [page1, page2, page3].flat_map { |page| page[:entities].map { |e| e[:id] } }
assert('pagination visits every entity exactly once', ids.uniq.length == 5 && ids.length == 5 && page3[:next_offset].nil?)
assert('pagination exposes explicit geometry units', page1[:geometry_units] == 'inches')
