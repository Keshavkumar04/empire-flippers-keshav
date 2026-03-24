class EmpireFlippersService
    API_URL = "https://api.empireflippers.com/api/v1/listings/list"
    PER_PAGE = 100
    MAX_PAGES = 3

    def fetch_listings
        all_listings = []
        page = 1

        loop do
            response = HTTParty.get(API_URL, query: { page: page, limit: PER_PAGE })

            unless response.success?
                Rails.logger.error("Error with api empire flippers on page #{page}")
                break
            end

            listings = response.parsed_response.dig("data", "listings") || []
            break if listings.empty?

            all_listings.concat(listings)
            page += 1
            break if page > MAX_PAGES
        end

        all_listings
    end

    def sync_listings
        listings_data = fetch_listings
        Rails.logger.info("Fecthed Listing")

        cnt = 0;

        listings_data.each do |item|
            listing = Listing.find_or_initialize_by(listing_number: item["listing_number"])

            listing.assign_attributes(
                listing_price: item["listing_price"],
                summary: item["summary"],
                listing_status: item["listing_status"],
            )

            if listing.save
                cnt += 1
            else
                Rails.logger.error("Failed to save")
            end
        end
        Rails.logger.info("saved #{cnt} list to database")
        cnt
    end
end