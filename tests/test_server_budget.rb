# Deterministic transport pressure tests without opening localhost sockets.
$LOAD_PATH.unshift(File.expand_path('stubs', __dir__))
require 'sketchup'
load File.expand_path('../su_mcp/su_mcp/main.rb', __dir__)

class BudgetSocket
  attr_reader :output, :closed
  def initialize(input = '', blocked: false)
    @input, @output, @blocked = input.b, ''.b, blocked
  end
  def read_nonblock(size, exception: false)
    return :wait_readable if @input.empty?
    @input.slice!(0, size)
  end
  def write_nonblock(data, exception: false)
    return :wait_writable if @blocked
    count = [data.bytesize, 17].min # force partial writes
    @output << data.byteslice(0, count)
    count
  end
  def close; @closed = true; end
  def unblock!; @blocked = false; end
end
class EmptyListener
  def accept_nonblock; raise IO::EAGAINWaitReadable; end
end

def server_for(*clients)
  server = SU_MCP::Server.new
  server.instance_variable_set(:@running, true)
  server.instance_variable_set(:@server, EmptyListener.new)
  server.instance_variable_set(:@clients, clients.to_h { |c| [c, ''.b] })
  server.instance_variable_set(:@writes, clients.to_h { |c| [c, ''.b] })
  server
end

def ping(id)
  JSON.generate(jsonrpc: '2.0', method: 'ping', id: id) + "\n"
end

def assert(message, condition)
  raise message unless condition
  puts "PASS #{message}"
end

busy = BudgetSocket.new((1..40).map { |i| ping(i) }.join)
peer = BudgetSocket.new(ping(99))
server = server_for(busy, peer)
server.send(:poll)
assert('command budget caps one tick', busy.output.lines.length <= SU_MCP::Server::MAX_COMMANDS_PER_TICK)
server.send(:poll)
assert('busy client cannot starve its peer', JSON.parse(peer.output)['id'] == 99)
10.times { server.send(:poll) }
assert('queued commands drain in order with partial writes', busy.output.lines.map { |l| JSON.parse(l)['id'] } == (1..40).to_a)

slow = BudgetSocket.new(ping(1), blocked: true)
peer = BudgetSocket.new(ping(2))
server = server_for(slow, peer)
3.times { server.send(:poll) }
assert('slow reader leaves other clients responsive', JSON.parse(peer.output)['id'] == 2)
assert('blocked response stays queued', !server.instance_variable_get(:@writes)[slow].empty?)
slow.unblock!
server.send(:poll)
assert('response resumes without data loss', JSON.parse(slow.output)['id'] == 1)

oversized = BudgetSocket.new
server = server_for(oversized)
server.instance_variable_get(:@clients)[oversized] << (' ' * (SU_MCP::Server::MAX_LINE_BYTES + 1)) << "\n"
server.send(:poll)
assert('complete oversized lines are rejected before dispatch', oversized.closed && oversized.output.empty?)

# A returned failure must abort just like a raised exception.
server = server_for
server.define_singleton_method(:dispatch_tool) { |_name, _args| { success: false } }
model = Sketchup.active_model
before = model.operations.length
response = server.send(:handle_tool_call, { 'params' => { 'name' => 'create_component' }, 'id' => 1 })
assert('reported mutation failure aborts operation', response[:error] && model.operations[before..].last == [:abort])
