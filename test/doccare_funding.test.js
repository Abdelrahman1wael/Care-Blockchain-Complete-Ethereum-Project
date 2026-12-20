const DocCareFunding = artifacts.require("DocCareFunding");

contract("DocCareFunding", (accounts) => {
  const admin = accounts[0];
  const beneficiary = accounts[1];
  const donor1 = accounts[2];
  const donor2 = accounts[3];
  const unauthorized = accounts[4];

  const targetAmount = web3.utils.toWei("5", "ether");
  const sampleDocHash = "QmDocCareVerifiedMedicalHash001";

  let instance;

  beforeEach(async () => {
    instance = await DocCareFunding.new({ from: admin });
  });

  async function expectRevert(promise, expectedReason) {
    try {
      await promise;
      assert.fail("Expected transaction to revert, but it succeeded");
    } catch (error) {
      if (expectedReason) {
        assert(
          error.message.includes(expectedReason),
          `Expected revert reason "${expectedReason}", got: ${error.message}`
        );
      }
    }
  }

  it("1. Admin creates assistance case (Success)", async () => {
    const tx = await instance.submitCase(beneficiary, targetAmount, sampleDocHash, {
      from: admin,
    });

    const count = await instance.caseCount();
    assert.equal(count.toNumber(), 1, "Case count should be 1");

    const caseData = await instance.getCase(1);
    assert.equal(caseData.id.toNumber(), 1);
    assert.equal(caseData.beneficiary, beneficiary);
    assert.equal(caseData.targetAmount.toString(), targetAmount);
    assert.equal(caseData.raisedAmount.toString(), "0");
    assert.equal(caseData.documentHash, sampleDocHash);
    assert.equal(caseData.status.toNumber(), 0, "Initial status should be Pending (0)");

    assert.equal(tx.logs[0].event, "CaseSubmitted");
  });

  it("2. Unauthorized user approves case (Rejected)", async () => {
    await instance.submitCase(beneficiary, targetAmount, sampleDocHash, { from: admin });

    await expectRevert(
      instance.reviewCase(1, true, { from: unauthorized }),
      "Only admin can perform this action"
    );

    const caseData = await instance.getCase(1);
    assert.equal(caseData.status.toNumber(), 0, "Status should remain Pending");
  });

  it("3. Donates to pending case (Rejected)", async () => {
    await instance.submitCase(beneficiary, targetAmount, sampleDocHash, { from: admin });

    await expectRevert(
      instance.donate(1, {
        from: donor1,
        value: web3.utils.toWei("1", "ether"),
      }),
      "Case is not approved for donations"
    );
  });

  it("4. Donates to approved case (Success)", async () => {
    await instance.submitCase(beneficiary, targetAmount, sampleDocHash, { from: admin });
    await instance.reviewCase(1, true, { from: admin });

    const donationWei = web3.utils.toWei("2", "ether");
    const tx = await instance.donate(1, { from: donor1, value: donationWei });

    const caseData = await instance.getCase(1);
    assert.equal(caseData.raisedAmount.toString(), donationWei);
    assert.equal(caseData.status.toNumber(), 1, "Status should be Approved (1)");

    const recorded = await instance.donations(1, donor1);
    assert.equal(recorded.toString(), donationWei, "Donor record should match");
    assert.equal(tx.logs[0].event, "DonationReceived");
  });

  it("5. Donation exceeds target (Rejected)", async () => {
    await instance.submitCase(beneficiary, targetAmount, sampleDocHash, { from: admin });
    await instance.reviewCase(1, true, { from: admin });

    await instance.donate(1, {
      from: donor1,
      value: web3.utils.toWei("4", "ether"),
    });

    await expectRevert(
      instance.donate(1, {
        from: donor2,
        value: web3.utils.toWei("2", "ether"),
      }),
      "Donation exceeds case target amount"
    );
  });

  it("6. Unauthorized withdrawal (Rejected)", async () => {
    await instance.submitCase(beneficiary, targetAmount, sampleDocHash, { from: admin });
    await instance.reviewCase(1, true, { from: admin });
    await instance.donate(1, {
      from: donor1,
      value: web3.utils.toWei("2", "ether"),
    });

    await expectRevert(
      instance.withdrawFunds(1, { from: unauthorized }),
      "Only beneficiary can withdraw"
    );
  });

  it("7. Beneficiary withdraws funds (Success)", async () => {
    await instance.submitCase(beneficiary, targetAmount, sampleDocHash, { from: admin });
    await instance.reviewCase(1, true, { from: admin });

    const donationWei = web3.utils.toWei("3", "ether");
    await instance.donate(1, { from: donor1, value: donationWei });

    const balanceBefore = web3.utils.toBN(await web3.eth.getBalance(beneficiary));
    const tx = await instance.withdrawFunds(1, { from: beneficiary });
    const receipt = await web3.eth.getTransaction(tx.tx);
    const gasUsed = web3.utils.toBN(tx.receipt.gasUsed);
    const gasPrice = web3.utils.toBN(receipt.gasPrice);
    const gasCost = gasUsed.mul(gasPrice);

    const balanceAfter = web3.utils.toBN(await web3.eth.getBalance(beneficiary));
    const expectedBalance = balanceBefore.add(web3.utils.toBN(donationWei)).sub(gasCost);

    assert.equal(
      balanceAfter.toString(),
      expectedBalance.toString(),
      "Beneficiary balance should increase by donated amount minus gas"
    );

    const caseData = await instance.getCase(1);
    assert.equal(caseData.withdrawnAmount.toString(), donationWei);
    assert.equal(tx.logs[0].event, "FundsWithdrawn");
  });
});
