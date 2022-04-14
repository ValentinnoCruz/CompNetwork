// Module
#include "../../includes/channels.h"
#include "../../includes/protocol.h"
#include "../../includes/packet.h"
#include "../interfaces/listInfo.h"
#define BEACON_PERIOD 9000 // ••• set timer period
#define NEIGHBORLIST_SIZE 255 // ••• set max size of neighbor list (255 nodes)

module NeighborDiscoveryP{
	//--- uses interfaces---
	uses interface Timer<TMilli> as beaconTimer;
	//•• Uses SimpleSend interface to forward recieved packet as broadcast
	uses interface SimpleSend as NeighborSender;

	//•• Uses the Receive interface to determine if received packet is meant for us
	uses interface Receive as MainReceive;
	
	// •• Provides the NeighborDiscovery interface in order to neighbor discover packets
	// ••••• provides interface to be used in "Node.nc"•••••
	provides interface NeighborDiscovery;
	
}

implementation{

	pack sendPackage;
	void makePack(pack *Package, uint16_t src, uint16_t dest, uint16_t TTL, uint16_t protocol, uint16_t seq, uint8_t* payload, uint8_t length);

	//•• set counter to 0 •• 
	uint16_t counter = 0;

	// ••• creating user defined data type 'neighborTables' and member def 'Neighbors' 
	//     w/ size of [neighborlist_szie (255)] ••• 
	struct neighborTableS Neighbors[NEIGHBORLIST_SIZE];

	// ••• creating  static storage function 'updateNeighborList' with data type 
	//	   'unint16_t' variable 'newSrc' •••	

	/* 	◘◘◘ 	updates NeighborList when called below,
				gets src variable and check in the list if it matches with the node
				- if so it will 
				1) reassign it 
				2) age with 5 
				3) then return. 
				-if NOT then
				means it was not found which means list is empty and it will start from 'counter = 0'
				1) it will assign with 'Neighbors[counter].age = 5' and 'counter++' 
		◘◘◘		2) then return	*/
	void updateNeighborList(uint16_t newSrc){
		uint32_t i = 0;

		// • here we are iterating our counter

		for (i = 0; i < NEIGHBORLIST_SIZE; i++){
			if (Neighbors[i].node == newSrc){
				Neighbors[i].age = 5;
				return;
			}
		}

		Neighbors[counter].node = newSrc;
		Neighbors[counter].age = 5;
		counter++;
	
		return;
	}

	// ◘◘ this function is refreshing the list so whenever some NEIGHBOR_channel changes it will change its .age and .node
	// ◘◘ with the change element
	void refreshNeighborList(){
		uint32_t i = 0;
		uint32_t j = 0;
	
		for(i = 0; i < NEIGHBORLIST_SIZE; i++){
			if(Neighbors[i].age > 1){
				Neighbors[i].age--;
			}
		}
	
		for(i = 0; i < NEIGHBORLIST_SIZE; i++){
			if(Neighbors[i].age == 1){
				for(j = i; j < NEIGHBORLIST_SIZE - 1; j++){
					Neighbors[j].node = Neighbors[j + 1].node;
					Neighbors[j].age = Neighbors[j + 1].age;
				}

			Neighbors[NEIGHBORLIST_SIZE - 1].node = 0;
			Neighbors[NEIGHBORLIST_SIZE - 1].age = 0;
			counter--;
			}
		}
	}

	// ◘◘ this function is returning the neighbor variable to the calling function to use the list in the function
	command neighborTableS* NeighborDiscovery.getNeighborList(){
		return Neighbors;
	}

	//◘◘ returns the counter when it 
	command uint16_t NeighborDiscovery.getNeighborListSize(){
		return counter;
	}

	//  •••••• start neighbordiscovery ••••••
	command void NeighborDiscovery.start(){
		dbg(NEIGHBOR_CHANNEL, "Starting Neighbor Discovery \n");
		call beaconTimer.startPeriodic(BEACON_PERIOD);
	}
	
	// •••••• print out neighborDiscovery ••••••
	command void NeighborDiscovery.print(){
		uint32_t i = 0;
		dbg(NEIGHBOR_CHANNEL, "_____________________________________\n");
		dbg(NEIGHBOR_CHANNEL, "••••• Printing Neighbors of %u •••••\n", TOS_NODE_ID);
		dbg(NEIGHBOR_CHANNEL, "-------------------------------------\n");
		for(i = 0; i < NEIGHBORLIST_SIZE; i++){
			if(Neighbors[i].node != 0){
				dbg(NEIGHBOR_CHANNEL, "• Neighbor %u, TTL %u \n", Neighbors[i].node, Neighbors[i].age);
			}
		}
	}

	event void beaconTimer.fired(){

		//dbg(NEIGHBOR_CHANNEL, "Sending Neighbor Packet\n");

		//•••• without "Test" our payload WONT WORK
		//◘◘ we are making the pack for the first time and then it sends the package and refresh the list.
		makePack(&sendPackage, TOS_NODE_ID, AM_BROADCAST_ADDR, 0, 0, PROTOCOL_PING, "test", PACKET_MAX_PAYLOAD_SIZE);
		call NeighborSender.send(sendPackage, AM_BROADCAST_ADDR);
		refreshNeighborList();
	}
	// ◘◘ 
	event message_t* MainReceive.receive(message_t* myMsg, void* payload, uint8_t len){
		pack *msg = (pack *) payload;
		//dbg(NEIGHBOR_CHANNEL, "NeighborDiscovery got Packet\n");
		// ◘◘ very similar to lined lists, connects nodes of messages and receiving messages
		if(msg->dest == AM_BROADCAST_ADDR){ // ◘◘ the msg dest (address) equals the receiving broadcast address
			msg->dest = msg->src;		    // ◘◘ if true the the msg is stored in the destination variable from src
			msg->src = TOS_NODE_ID;			
			msg->protocol = PROTOCOL_PINGREPLY;
			call NeighborSender.send(*msg, msg->dest);
		}else if(msg->dest == TOS_NODE_ID){
			updateNeighborList(msg->src);
		}
		return myMsg;
	}

	// ◘◘ 
	void makePack(pack *Package, uint16_t src, uint16_t dest, uint16_t TTL, uint16_t protocol, uint16_t seq, uint8_t* payload, uint8_t length){
		Package->src = src;
		Package->dest = dest;
		Package->TTL = TTL;
		Package->seq = seq;
		Package->protocol = protocol;
		memcpy(Package->payload, payload, length);
	}
}
