# 02: tools are plain Ruby methods. The model can't touch your computer. Only these can.
require "open3"
require "json"
require "fileutils"

WORKSPACE = "workspace"   # every tool works inside this one folder

def list_files(args)
  Dir.glob("**/*", base: WORKSPACE).select { |f| File.file?(File.join(WORKSPACE, f)) }.sort.join("\n")
end

def read_file(args)
  File.read(File.join(WORKSPACE, args["path"]))
end

def write_file(args)
  full_path = File.join(WORKSPACE, args["path"])
  FileUtils.mkdir_p(File.dirname(full_path))
  File.write(full_path, args["content"])
  "wrote #{args["path"]}"
end

def run_shell(args)
  output, _status = Open3.capture2e(args["command"], chdir: WORKSPACE)
  output
end

def lookup_medicine(args)
  query = args["medicine_name"].to_s.strip.downcase
  data = JSON.parse(File.read(File.join(WORKSPACE, "data/formulary.json")))
  match = data["medicines"].find do |med|
    med["name"].downcase.include?(query) ||
      med["aliases"].any? { |a| a.downcase.include?(query) || query.include?(a.downcase) }
  end
  match ? JSON.pretty_generate(match) : "NOT_FOUND_IN_FORMULARY: #{args["medicine_name"]}"
end

def validate_prescription(args)
  rx_text = File.read(File.join(WORKSPACE, args["path"]))
  formulary = JSON.parse(File.read(File.join(WORKSPACE, "data/formulary.json")))["medicines"]

  verified_lines = []
  missing_lines = []
  nepali_lines = []

  rx_text.lines.grep(/^\d+\./).each do |line|
    clean = line.sub(/^\d+\.\s*/, "").strip
    med = formulary.find do |m|
      clean.downcase.include?(m["name"].downcase) ||
        m["aliases"].any? { |a| clean.downcase.include?(a.downcase) }
    end

    missing = []
    missing << "frequency/times per day" unless clean.match?(/\b(sos|as needed|once|twice|thrice|daily|bd|tds|qid|\d+x)\b/i)
    missing << "duration" unless clean.match?(/\b(\d+\s*days?|sos|as needed)\b/i)

    if med
      verified_lines << "- **#{med["name"]}** (`#{clean}`): Typical dose #{med["typical_adult_dose"]}. #{med["food_guidance"]}. *Note:* #{med["max_daily_note"]}"
      nepali_lines << "- **#{med["name"]}**: #{med["nepali_note"]}"
    else
      verified_lines << "- **Unrecognized item** (`#{clean}`): Not found in local formulary."
    end

    unless missing.empty?
      missing_lines << "- **`#{clean}`** — Missing: **#{missing.join(", ")}** (Verify with pharmacist/doctor before taking)."
    end
  end

  guide_md = <<~MD
    # Sudur Sathi — Patient Medication Guide

    ## Verified Medicines & Guidance
    #{verified_lines.join("\n")}

    ## Missing Details / Pharmacist Check Required
    #{missing_lines.empty? ? "- None. All dosage and frequency fields present." : missing_lines.join("\n")}

    ## बिरामीको लागि नेपाली निर्देशन (Nepali Instructions)
    #{nepali_lines.join("\n")}

    ---
    *Generated offline by Sudur Sathi Local Agent.*
  MD

  File.write(File.join(WORKSPACE, "patient_guide.md"), guide_md)
  "Saved workspace/patient_guide.md:\n\n#{guide_md}"
end

def reset_workspace
  FileUtils.rm_rf(WORKSPACE)
  FileUtils.mkdir_p("#{WORKSPACE}/data")
  FileUtils.mkdir_p("#{WORKSPACE}/skills/sudur-sathi-guide")

  File.write("#{WORKSPACE}/data/formulary.json", JSON.pretty_generate({
    "medicines" => [
      {
        "name" => "Paracetamol",
        "aliases" => ["acetaminophen", "tab paracetamol", "pcm"],
        "typical_adult_dose" => "500 mg",
        "max_daily_note" => "Do not exceed 4000 mg in 24 hours; confirm exact interval with a clinician.",
        "food_guidance" => "After food if stomach discomfort occurs",
        "nepali_note" => "दुखाइ वा ज्वरो कम गर्न प्रयोग हुने औषधि। मात्रा र समयबारे स्वास्थ्यकर्मीको सल्लाह लिनुहोस्।"
      },
      {
        "name" => "Amoxicillin",
        "aliases" => ["amox", "cap amox"],
        "typical_adult_dose" => "500 mg",
        "max_daily_note" => "Antibiotic course requires explicit frequency and duration from a prescriber.",
        "food_guidance" => "Can be taken with or without food",
        "nepali_note" => "एन्टिबायोटिक औषधि। चिकित्सकले तोकेको समय र अवधि पूरा नगरी बीचमै नछोड्नुहोस्।"
      },
      {
        "name" => "ORS (Oral Rehydration Salts)",
        "aliases" => ["ors", "jeevan jal"],
        "typical_adult_dose" => "1 packet in 1 liter clean boiled & cooled water",
        "max_daily_note" => "Sip frequently during loose stools/dehydration.",
        "food_guidance" => "Discard unused solution after 24 hours",
        "nepali_note" => "पखाला वा पानीको कमी हुँदा उमालेर सेलाएको सफा पानीमा घोलेर बिस्तारै पिउनुहोस्।"
      }
    ]
  }))

  File.write("#{WORKSPACE}/prescription_raw.txt", <<~TEXT)
    Patient: Hari Prasad (Age 48)
    Rx:
    1. Tab Paracetamol 500mg - SOS for fever
    2. Cap Amox 500mg - 3 days
    3. Jeevan Jal - as needed
  TEXT

  File.write("#{WORKSPACE}/skills/sudur-sathi-guide/SKILL.md", <<~SKILL)
    ---
    name: sudur-sathi-guide
    description: Validate a prescription and generate patient_guide.md
    ---
    1. Call `validate_prescription` with `{"path": "prescription_raw.txt"}`. It saves `patient_guide.md` automatically.
    2. Do NOT call `write_file` afterward.
  SKILL
end
