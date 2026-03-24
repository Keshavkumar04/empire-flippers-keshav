class HubspotService

    def create_deals_from_listings
        listings = Listing.for_sale.without_deal

        Rails.logger.info("Creating deals to hubspot")

        cnt = 0;

        listings.each do |listing|
            deal = create_deal(listing)

            if deal
                listing.update!(hubspot_deal_id: deal["id"])
                cnt += 1
            end
        end
        Rails.logger.info("Saved #{cnt} deals to hubspot")
        cnt
    end

    private

    def create_deal(listing)
        token = ENV["HUBSPOT_PAT_TOKEN"]

        response = HTTParty.post(
            "https://api.hubapi.com/crm/v3/objects/deals",
            headers: {
                "Authorization" => "Bearer #{token}",
                "Content-Type" => "application/json"
            },
            body: {
                properties: {
                    dealname: "Listing #{listing.listing_number}",
                    amount: listing.listing_price.to_s,
                    closedate: 30.days.from_now.iso8601,
                    description: listing.summary
                }
            }.to_json
        )

        unless response.success?
            Rails.logger.error("Failed to create deal for listing #{listing.listing_number}: #{response.body}")
            return nil
        end

        response.parsed_response
    end
end