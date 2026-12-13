/*
This Stock.java is representing the seller's stock which shows which item is for sale, how much is left and how long the sale has left.
It is based on Resource.java from the W3 Task 10 lab solution.
One Stock object is shared by every BuyerHandler thread and the SaleTimer thread, so every method is synchronsed.
It allows to read or change the stock at a time.
*/

class Stock
{
	// The goods the seller sells in the order they go on sale.
	private String[] items = {"apples", "pears", "plums", "grapes"};
	private int itemIndex = 0;
	private int amountLeft;
	private int startAmount;
	private long saleStart;
	private final long SALE_MS = 60000;

	// We start selling the first item with the given amount.
	public Stock(int startAmount)
	{
		this.startAmount = startAmount;
		amountLeft = startAmount;
		saleStart = System.currentTimeMillis();
	}

	// The item for sale now, and how much of it is left.
	public synchronized String getItem()      { return items[itemIndex]; }
	public synchronized int getAmountLeft()   { return amountLeft; }

	public synchronized long getSecondsLeft()
	{
		long msLeft = SALE_MS - (System.currentTimeMillis() - saleStart);
		// rounding up
		return Math.max(0, (msLeft + 999) / 1000);
	}

	/*
	This replaces takeOne() from the lab solution.
	Try to buy an amount of the current item.
	It fails straight away if the amount isn't valid.
	The original  code waited until stock was available but a buyer should get an answer immediately.
	It Returns the amount left after the sale or -1 if it failed.
	*/
	public synchronized int buy(int amount)
	{
		if (amount <= 0 || amount > amountLeft || getSecondsLeft() == 0)
			return -1;
		amountLeft -= amount;
		return amountLeft;
	}
/*
	This replaces addOne() from the lab.
	It puts the next item up for sale with a new amount and restarts the timer.
	After grapes it goes back to apples so any item that didn't sell out is automatically put up for sale again later.
*/
	public synchronized void nextItem()
	{
		itemIndex = (itemIndex + 1) % items.length;
		amountLeft = startAmount;
		saleStart = System.currentTimeMillis();
	}

	// This just tells the buyer what's for sale, how much and the time left.
	public synchronized String status()
	{
		if (amountLeft == 0)
			return "SOLD OUT: " + getItem() + ". Next item coming soon.";
		return "FOR SALE: " + amountLeft + " kg of " + getItem()
			+ ", " + getSecondsLeft() + "s left";
	}
}