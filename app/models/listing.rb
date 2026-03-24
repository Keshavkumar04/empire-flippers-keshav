class Listing < ApplicationRecord
    validates :listing_number, presence: true, uniqueness: true

    scope :for_sale, -> { where(listing_status: "For Sale")}
    scope :without_deal, -> { where(hubspot_deal_id: nil)}
end
