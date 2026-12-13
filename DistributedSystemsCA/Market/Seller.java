/*
This Seller.java is the seller node for the electronic fruit market.
It is based on ResourceServer.java from the W3 Task 10 lab solution.
The the list of clients and broadcast idea taken from ChatServer.java in the W3 Task 7 lab solution.
*/

import java.io.*;
import java.net.*;
import java.util.ArrayList;
import java.util.List;

public class Seller
{
	public static int sellerId;
	private static ServerSocket servSocket;
	private static List<BuyerHandler> buyers = new ArrayList<BuyerHandler>();


	// Every buyer that's currently in the market so the seller can send messages to all of them.
	public static void main(String[] args)	throws IOException
	{
		// The seller's ID and port now come from the command line.
		if (args.length < 1) {
			System.out.println("Usage: java Seller <sellerID> [port]");
			return;
		}
		sellerId = Integer.parseInt(args[0]);
		int port = args.length > 1 ? Integer.parseInt(args[1]) : 1234;

		// Start listening for buyers on the port
		try
		{
			servSocket = new ServerSocket(port);
		}
		catch (IOException e)
		{
			System.out.println("\nUnable to set up port!");
			System.exit(1);
		}


		// Here the code creates the seller's stock, starting with 5 kg of each item.
		// This one Stock object is shared by every thread.
		Stock stock = new Stock(5);		

		// This code starts the timer thread that runs the 60 second selling period and moves on to the next item.
		SaleTimer timer = new SaleTimer(stock);
		timer.start();


		// This keeps accepting buyers for as long as the seller runs.
		// Each buyer gets its own BuyerHandler thread, so many buyers can be served at the same time.
		do
		{
			// Wait for a buyer to connect.
			Socket client = servSocket.accept(); 
			System.out.println("\nNew client accepted.\n");

			// Here we give the buyer its own thread which passes through connection and the shared stock.
			BuyerHandler handler = new BuyerHandler(client,stock);

			handler.start();
		}while (true);
	}

	/* 
		This adds a buyer to the market and returns false if another buyer already has the same ID to make sure every buyer in the market has a unique ID.
		It's synchronised because many buyer threads can join at the same time.
		*/
	
		public static synchronized boolean register(BuyerHandler handler)
	{
		for (BuyerHandler b : buyers)
			if (b.getBuyerId() == handler.getBuyerId())
				return false;
		buyers.add(handler);
		System.out.println("Buyer " + handler.getBuyerId() + " joined. (" + buyers.size() + " buyers)");
		return true;
	}

	// Remove a buyer from the market when they leave or disconnect.
	public static synchronized void unregister(BuyerHandler handler)
	{
		if (buyers.remove(handler))
			System.out.println("Buyer " + handler.getBuyerId() + " left. (" + buyers.size() + " buyers)");
	}

	// Send a message to every buyer, it's sycnhronised so the list isnt changing while we go through it.
	public static synchronized void broadcast(String message)
	{
		System.out.println("[to all] " + message);
		for (BuyerHandler b : buyers)
			b.send(message);
	}

}
