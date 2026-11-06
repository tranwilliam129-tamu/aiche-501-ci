class ReportCsv
  # Quote every field and neutralize spreadsheet formulas in user-entered text.
  # This small encoder avoids adding a CSV gem just for two download formats.
  def self.generate(rows)
    rows.map do |row|
      row.map do |value|
        text = value.to_s
        text = "'#{text}" if text.match?(/\A[[:space:]]*[=+@-]/) || text.start_with?("\t", "\r", "\n")
        '"' + text.gsub('"', '""') + '"'
      end.join(",")
    end.join("\r\n") + "\r\n"
  end
end
