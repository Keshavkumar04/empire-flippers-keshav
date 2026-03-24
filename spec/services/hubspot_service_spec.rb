require "rails_helper"

RSpec.describe HubspotService do
  subject(:service) { described_class.new }

  let!(:listing_one) do
    Listing.create!(
      listing_number: 91258,
      listing_price: 1293233,
      summary: "A profitable Amazon FBA business selling health supplements.",
      listing_status: "For Sale",
      hubspot_deal_id: nil
    )
  end

  let!(:listing_two) do
    Listing.create!(
      listing_number: 91300,
      listing_price: 500000,
      summary: "SaaS business with recurring revenue.",
      listing_status: "For Sale",
      hubspot_deal_id: nil
    )
  end

  let(:hubspot_api_url) { "https://api.hubapi.com/crm/v3/objects/deals" }

  let(:successful_deal_response) do
    ->(listing) {
      instance_double(
        HTTParty::Response,
        success?: true,
        parsed_response: {
          "id" => "deal_#{listing.listing_number}",
          "properties" => {
            "dealname" => "Listing #{listing.listing_number}",
            "amount" => listing.listing_price.to_s,
            "description" => listing.summary
          }
        }
      )
    }
  end

  let(:failed_deal_response) do
    instance_double(
      HTTParty::Response,
      success?: false,
      body: '{"status":"error","message":"Invalid input"}'
    )
  end

  describe "#create_deals_from_listings" do
    it "creates deals for all for-sale listings without a deal" do
      allow(HTTParty).to receive(:post).and_return(
        successful_deal_response.call(listing_one),
        successful_deal_response.call(listing_two)
      )

      result = service.create_deals_from_listings

      expect(result).to eq(2)
      expect(listing_one.reload.hubspot_deal_id).to eq("deal_91258")
      expect(listing_two.reload.hubspot_deal_id).to eq("deal_91300")
    end

    it "skips listings that already have a deal" do
      listing_one.update!(hubspot_deal_id: "existing_deal_123")

      allow(HTTParty).to receive(:post).and_return(successful_deal_response.call(listing_two))

      result = service.create_deals_from_listings

      expect(result).to eq(1)
      expect(listing_one.reload.hubspot_deal_id).to eq("existing_deal_123")
      expect(listing_two.reload.hubspot_deal_id).to eq("deal_91300")
    end

    it "skips listings that are not for sale" do
      listing_one.update!(listing_status: "Sold")

      allow(HTTParty).to receive(:post).and_return(successful_deal_response.call(listing_two))

      result = service.create_deals_from_listings

      expect(result).to eq(1)
      expect(listing_one.reload.hubspot_deal_id).to be_nil
    end

    it "does not update listing when deal creation fails" do
      allow(HTTParty).to receive(:post).and_return(failed_deal_response)

      result = service.create_deals_from_listings

      expect(result).to eq(0)
      expect(listing_one.reload.hubspot_deal_id).to be_nil
      expect(listing_two.reload.hubspot_deal_id).to be_nil
    end

    it "handles partial failures — succeeds for some, fails for others" do
      allow(HTTParty).to receive(:post).and_return(
        successful_deal_response.call(listing_one),
        failed_deal_response
      )

      result = service.create_deals_from_listings

      expect(result).to eq(1)
      expect(listing_one.reload.hubspot_deal_id).to eq("deal_91258")
      expect(listing_two.reload.hubspot_deal_id).to be_nil
    end

    it "returns 0 when no listings need deals" do
      listing_one.update!(hubspot_deal_id: "deal_1")
      listing_two.update!(hubspot_deal_id: "deal_2")

      result = service.create_deals_from_listings

      expect(result).to eq(0)
    end
  end

  describe "create_deal (private)" do
    it "sends correct payload to HubSpot API" do
      freeze_time = Time.zone.parse("2026-03-25 12:00:00")
      allow(Time).to receive(:now).and_return(freeze_time)
      allow(Time.zone).to receive(:now).and_return(freeze_time)

      allow(HTTParty).to receive(:post).and_return(successful_deal_response.call(listing_one))

      service.send(:create_deal, listing_one)

      expect(HTTParty).to have_received(:post).with(
        hubspot_api_url,
        hash_including(
          headers: hash_including(
            "Content-Type" => "application/json"
          ),
          body: a_string_including(
            '"dealname":"Listing 91258"',
            '"amount":"1293233.0"',
            '"description":"A profitable Amazon FBA business selling health supplements."'
          )
        )
      )
    end

    it "includes Authorization header with Bearer token" do
      allow(HTTParty).to receive(:post).and_return(successful_deal_response.call(listing_one))

      service.send(:create_deal, listing_one)

      expect(HTTParty).to have_received(:post).with(
        hubspot_api_url,
        hash_including(
          headers: hash_including("Authorization" => a_string_starting_with("Bearer "))
        )
      )
    end

    it "returns nil on API failure" do
      allow(HTTParty).to receive(:post).and_return(failed_deal_response)

      result = service.send(:create_deal, listing_one)

      expect(result).to be_nil
    end

    it "returns parsed response on success" do
      allow(HTTParty).to receive(:post).and_return(successful_deal_response.call(listing_one))

      result = service.send(:create_deal, listing_one)

      expect(result["id"]).to eq("deal_91258")
      expect(result["properties"]["dealname"]).to eq("Listing 91258")
    end
  end
end
