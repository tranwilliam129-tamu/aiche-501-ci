require "rails_helper"

RSpec.describe ReportCsv do
  it "quotes delimiters, quotes, newlines, and blanks with CRLF row endings" do
    expect(described_class.generate([ [ "a,b", 'a"b', "a\nb", nil, 2 ] ])).to eq("\"a,b\",\"a\"\"b\",\"a\nb\",\"\",\"2\"\r\n")
  end

  it "neutralizes leading formula markers including those after whitespace" do
    [ "=1+1", "+1", "-1", "@SUM(A1)", "  =1", "\ttext", "\rtext", "\ntext" ].each do |value|
      expect(described_class.generate([ [ value ] ])).to start_with("\"'")
    end
  end
end
