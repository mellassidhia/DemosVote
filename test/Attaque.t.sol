// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import {Test} from "forge-std/Test.sol";
import {DemosVote} from "../src/DemosVote_vulnerable.sol";
import {DemosVote_Attaquant} from "../src/DemosVote_Attaquant.sol";

contract AttaqueVulnerableTest is Test {
    DemosVote vote;
    DemosVote_Attaquant attaquant;
    address alice = address(0xA11CE);

    function setUp() public {
        vote = new DemosVote();
        attaquant = new DemosVote_Attaquant(address(vote));
        string[] memory opts = new string[](2);
        opts[0] = "Oui";
        opts[1] = "Non";
        vote.creerScrutin("Question ?", opts, 24);
    }

    function test_F1_PriseControleAdmin() public {
        attaquant.attaqueAdmin();
        assertEq(vote.administrateur(), address(attaquant));
    }

    function test_F2_EcraserScrutinEffaceLesVotes() public {
        vote.inscrireElecteur(alice);
        vm.prank(alice);
        vote.voter(0);
        assertEq(vote.obtenirResultat(0), 1);

        attaquant.attaqueEcraser();

        assertEq(vote.obtenirQuestion(), "Question truquee");
        assertEq(vote.obtenirResultat(0), 0); // the vote disappeared
        assertEq(vote.totalVotes(), 1);       // but the total still says 1
    }

    function test_F3_DoubleVote() public {
        attaquant.attaqueDoubleVote(0);
        assertEq(vote.obtenirResultat(0), 2); // 1 address, 2 votes
        assertEq(vote.totalVotes(), 2);
    }

    function test_F3_ElecteursFantomes() public {
        attaquant.attaqueFantomes(1, 5);
        assertEq(vote.obtenirResultat(1), 5); // 5 fake voters
    }

    function test_F4_DesinscrireApresVote() public {
        vote.inscrireElecteur(alice);
        vm.prank(alice);
        vote.voter(0);

        attaquant.attaqueDesinscrire(alice);

        (bool inscrit, bool aVote, ) = vote.electeurs(alice);
        assertFalse(inscrit);
        assertFalse(aVote);                   // her record is gone
        assertEq(vote.obtenirResultat(0), 1); // her vote is still counted
    }

    function test_F5_ProlongerApresLaFin() public {
        vote.inscrireElecteur(alice);
        vm.warp(block.timestamp + 48 hours);

        vm.prank(alice);
        vm.expectRevert("Vote ferme");
        vote.voter(0);

        attaquant.attaqueProlonger();

        vm.prank(alice);
        vote.voter(0);                        // now it works again
        assertEq(vote.obtenirResultat(0), 1);
    }

    function test_F6_ClotureAnticipee() public {
        vote.inscrireElecteur(alice);
        attaquant.attaqueCloture();

        vm.prank(alice);
        vm.expectRevert("Le scrutin n'est pas actif");
        vote.voter(0);
    }

    function test_F7_AnnulerScrutin() public {
        vote.inscrireElecteur(alice);
        attaquant.attaqueAnnuler();

        vm.prank(alice);
        vm.expectRevert("Le scrutin n'est pas actif");
        vote.voter(0);
    }
}
