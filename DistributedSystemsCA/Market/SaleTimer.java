/*
The SaleTimer.java runs in the background on the seller. 
This is based on the Producer.java from the W3 task 10 solution.
The original producer asked for 1 resource at random times but this thread allows running the selling period for each time.
*/
class SaleTimer extends Thread
{

	private Stock stock;

	public SaleTimer(Stock stock)
	{
		this.stock = stock;
	}

	public void run()
	{
		// Keep checking the sale for as long as the seller is running.
		do
		{
			// wait a second between checks
			try
			{
				sleep(1000);
			}
			catch (InterruptedException e)
			{
				System.out.println(e.toString());
			}

			String message = null;
			// The code locks the stock so no buyer can buy while we check and possibly change the item
			synchronized (stock)
			{
				long secs = stock.getSecondsLeft();
				// If the item is sold out or its 60 seconds are up put the next item up for sale.
				if (stock.getAmountLeft() == 0 || secs == 0)
				{
					int unsold = stock.getAmountLeft();
					String oldItem = stock.getItem();
					stock.nextItem();
					// Time ran out but there are some stock left, print the amount that wasnlt sold. We'll see the stock again later for this item since it runs in a cycle.
					if (unsold > 0)
						message = "Time up for " + oldItem + " (" + unsold + " kg unsold). " + stock.status();
					else
						// The item sold out, now it announces the new item.
						message = "New item! " + stock.status();
				}
				// Otherwise, remind buyers of the time left every 10 seconds.
				else if (secs % 10 == 0)
					message = "Time left: " + secs + "s for " + stock.getAmountLeft() + " kg of " + stock.getItem();
			}
			// Send the message to all buyers after releasing the stock so buyers aren;t held up while messages are sent.
			if (message != null)
				Seller.broadcast(message);
		}while (true);
		}
}
