require "rails_helper"

RSpec.describe GoogleSignIn do
  include_context "sample records"

  before { Role.find_or_create_by!(name: "student") }

  [ nil, "", " " ].each do |uid|
    it "[A5T-15][Rainy day] rejects a missing or blank identity #{uid.inspect}" do
      expect { described_class.call(google_auth(uid: uid)) }.to raise_error(GoogleSignIn::Error)
    end
  end

  it "[A5T-15][Rainy day] rejects a different provider or inconsistent subject" do
    auth = google_auth
    auth.provider = "other"
    expect { described_class.call(auth) }.to raise_error(GoogleSignIn::Error)
    auth.provider = "google_oauth2"
    auth.extra.raw_info.sub = "someone-else"
    expect { described_class.call(auth) }.to raise_error(GoogleSignIn::Error)
  end

  it "[A5T-15][Rainy day] does not trust an email or hosted domain provided outside Google's userinfo" do
    member
    auth = google_auth(email: member.email)
    auth.info.hd = "example.com"
    expect { described_class.call(auth) }.to raise_error(GoogleSignIn::Error)
    auth.extra.raw_info.delete("email")
    expect { described_class.call(auth) }.to raise_error(GoogleSignIn::Error)
    expect(member.reload.google_uid).to be_nil
  end

  it "[A5T-15][Sunny day] does not overwrite any existing fields when linking" do
    member.update!(email: "legacy@gmail.com")
    original = member.attributes.except("google_uid", "google_name", "updated_at")
    described_class.call(google_auth(email: member.email))
    expect(member.reload.attributes.except("google_uid", "google_name", "updated_at")).to eq(original)
  end

  it "[A5T-15][Rainy day] re-reads the stable UID after losing a uniqueness race" do
    member.update!(google_uid: "google-123")
    # Simulate a concurrent first login winning after our initial lookup.
    allow(Member).to receive(:find_by).and_call_original
    allow(Member).to receive(:find_by).with(google_uid: "google-123").and_return(nil, member)
    expect { expect(described_class.call(google_auth)).to eq(member) }.not_to change(Member, :count)
    expect(member.reload.role).to eq(member_role)
  end

  it "[A5T-15][Rainy day] fails gracefully if persistence remains invalid, without a partially linked record" do
    auth = google_auth(first_name: "n" * 300)
    # Model validation failure exercises rollback and the bounded retry.
    allow_any_instance_of(Member).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(Member.new))
    expect do
      expect { described_class.call(auth) }.to raise_error(GoogleSignIn::Error)
    end.not_to change(Member, :count)
  end
end
