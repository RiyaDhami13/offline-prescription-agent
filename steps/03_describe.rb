# 03: describe the tools to the model, then ask with them. It can't run anything. It can only ask.
require_relative "01_ask"
require_relative "02_tools"

# A tool description is just data: a name, what it does, what it needs.
def describe(name, what, *params)
  props = params.to_h { |param| [param, { type: "string" }] }
  { type: "function",
    function: { name: name, description: what,
                parameters: { type: "object", properties: props,
                              required: params } } }
end

TOOL_SPECS = [
  describe("list_files",      "List all files in the workspace folder"),
  describe("read_file",       "Read a file", "path"),
  describe("write_file",      "Create or replace a file", "path", "content"),
  describe("run_shell",       "Run a command; output and errors come back", "command"),
  describe("lookup_medicine", "Look up medicine details, typical dose, and Nepali notes in the local formulary", "medicine_name"),
  describe("validate_prescription", "Validate all medicines and check missing dosage/frequency fields in a prescription file", "path")
]

SYSTEM = <<~PROMPT
  You are Sudur Sathi, an offline rural healthcare prescription validation agent.
  1. Call validate_prescription with {"path": "prescription_raw.txt"} first.
  2. Never pass a filename to lookup_medicine.
  3. Write patient_guide.md using write_file with all sections from SKILL.md, including both English and Nepali guidance and all missing_fields warnings.
  Answer briefly when finished.
PROMPT

def start(task)                                  # the job, then the task
  files = list_files({}).split.join(", ")        # step 2: what's here now
  [{ role: "system", content: "#{SYSTEM}Files in the folder: #{files}" },
  { role: "user", content: task }]
end

if $PROGRAM_NAME == __FILE__
  reply = ask(start(ARGV.join(" ")), tools: TOOL_SPECS)   # step 1 + tools
  call  = reply["tool_calls"].first
  puts "It asks for: #{call["function"].to_json}"
  puts "(Nothing ran. It can only ask.)"
end
