class SyncListingsJob
  include Sidekiq::Job

  def perform
    Rails.logger.info("Starting daily listings sync...")

    empire_service = EmpireFlippersService.new
    hubspot_service = HubspotService.new

    synced = empire_service.sync_listings
    Rails.logger.info("Synced #{synced} listings from Empire Flippers")

    deals = hubspot_service.create_deals_from_listings
    Rails.logger.info("Created #{deals} deals in HubSpot")
  end
end
