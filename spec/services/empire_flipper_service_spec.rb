require "rails_helper"
require_relative "../../app/services/empire_flippers_service"

RSpec.describe EmpireFlippersService do
  subject(:service) { described_class.new }

  let(:api_url) { EmpireFlippersService::API_URL }

  let(:page1_listings) do
    [
      {
        "listing_number" => 91258,
        "listing_price" => 1293233,
        "summary" => "A profitable Amazon FBA business selling health supplements.",
        "listing_status" => "For Sale"
      },
      {
        "listing_number" => 91300,
        "listing_price" => 500000,
        "summary" => "SaaS business with recurring revenue.",
        "listing_status" => "For Sale"
      }
    ]
  end

  let(:page2_listings) do
    [
      {
        "listing_number" => 91350,
        "listing_price" => 250000,
        "summary" => "Content site monetized with display ads.",
        "listing_status" => "Sold"
      }
    ]
  end

  let(:page1_response) do
    instance_double(HTTParty::Response, success?: true, parsed_response: { "data" => { "listings" => page1_listings } })
  end

  let(:page2_response) do
    instance_double(HTTParty::Response, success?: true, parsed_response: { "data" => { "listings" => page2_listings } })
  end

  let(:empty_page_response) do
    instance_double(HTTParty::Response, success?: true, parsed_response: { "data" => { "listings" => [] } })
  end

  let(:failed_response) do
    instance_double(HTTParty::Response, success?: false)
  end

  describe "#fetch_listings" do
    it "fetches all listings across multiple pages" do
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 1, limit: 100 }).and_return(page1_response)
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 2, limit: 100 }).and_return(page2_response)
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 3, limit: 100 }).and_return(empty_page_response)

      result = service.fetch_listings

      expect(result.length).to eq(3)
      expect(result).to eq(page1_listings + page2_listings)
    end

    it "stops paginating when a page returns empty listings" do
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 1, limit: 100 }).and_return(page1_response)
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 2, limit: 100 }).and_return(empty_page_response)

      result = service.fetch_listings

      expect(result).to eq(page1_listings)
      expect(HTTParty).not_to have_received(:get).with(api_url, query: { page: 3, limit: 100 })
    end

    it "returns an empty array when first page fails" do
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 1, limit: 100 }).and_return(failed_response)

      result = service.fetch_listings

      expect(result).to eq([])
    end

    it "returns partial results when a later page fails" do
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 1, limit: 100 }).and_return(page1_response)
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 2, limit: 100 }).and_return(failed_response)

      result = service.fetch_listings

      expect(result).to eq(page1_listings)
    end

    it "returns an empty array when listings key is missing" do
      no_key_response = instance_double(
        HTTParty::Response,
        success?: true,
        parsed_response: { "data" => {} }
      )
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 1, limit: 100 }).and_return(no_key_response)

      result = service.fetch_listings

      expect(result).to eq([])
    end
  end

  describe "#sync_listings" do
    before do
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 1, limit: 100 }).and_return(page1_response)
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 2, limit: 100 }).and_return(page2_response)
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 3, limit: 100 }).and_return(empty_page_response)
    end

    it "creates new listings in the database" do
      expect { service.sync_listings }.to change(Listing, :count).by(3)
    end

    it "returns the count of synced listings" do
      expect(service.sync_listings).to eq(3)
    end

    it "saves listing attributes correctly" do
      service.sync_listings

      listing = Listing.find_by(listing_number: 91258)

      expect(listing.listing_price).to eq(1293233)
      expect(listing.summary).to eq("A profitable Amazon FBA business selling health supplements.")
      expect(listing.listing_status).to eq("For Sale")
    end

    it "updates existing listings instead of duplicating" do
      Listing.create!(listing_number: 91258, listing_price: 100, listing_status: "For Sale")

      expect { service.sync_listings }.to change(Listing, :count).by(2)

      listing = Listing.find_by(listing_number: 91258)
      expect(listing.listing_price).to eq(1293233)
    end

    it "returns 0 when API fails" do
      allow(HTTParty).to receive(:get)
        .with(api_url, query: { page: 1, limit: 100 }).and_return(failed_response)

      expect(service.sync_listings).to eq(0)
    end
  end
end
